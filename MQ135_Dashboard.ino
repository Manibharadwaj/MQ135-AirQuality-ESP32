/*
  MQ-135 + DHT22 + OLED + ESP32 Web Dashboard
  - Stable read + calibration + named gases
  - OLED + Serial CSV + Web UI with cards, colors, header/footer
  - ESP32
*/

#include <WiFi.h>
#include <WebServer.h>
#include <Wire.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include "DHT.h"

// ---------- USER CONFIG ----------
#define USE_OLED true
#define SCREEN_WIDTH 128
#define SCREEN_HEIGHT 64
#define OLED_ADDR 0x3C

const char* WIFI_SSID = "XXXXXXX";
const char* WIFI_PASS = "xxxxxxxx";

#define SENSOR_PIN 34
#define RL 10000.0
#define VCC 5.0
#define CALIBRATION_TIME 60UL
#define CALIB_SAMPLES 200

#define DHTPIN 4
#define DHTTYPE DHT22
DHT dht(DHTPIN, DHTTYPE);
// --------------------------------

#if USE_OLED
Adafruit_SSD1306 display(SCREEN_WIDTH, SCREEN_HEIGHT, &Wire, -1);
#endif

WebServer server(80);
unsigned long startMillis;
bool calibrated = false;
float Ro = 10000.0;

// Gas curves
struct GasCurve { float a; float b; const char* name; };
GasCurve curves[] = {
  { 9.83e3, -2.334f, "NH3 (ppm)" },
  { 4.91e2, -1.179f, "CO (ppm)" },
  { 1.50e3, -1.4f,   "NOx (ppm)" }
};
int GAS_COUNT = sizeof(curves)/sizeof(curves[0]);

// ---------- HELPERS ----------
float readRawAverage(int samples=10, int delayMs=5){
  long sum = 0;
  for(int i=0;i<samples;i++){
    sum += analogRead(SENSOR_PIN);
    delay(delayMs);
  }
  return (float)sum / samples;
}

float rawToVoltage(float raw){ return raw * (3.3f / 4095.0f); }
float voltageToRs(float vout){ return (vout <= 0.0001) ? 1e9 : (VCC - vout) * RL / vout; }
float ratioToPPM(float ratio, GasCurve &g){ return (ratio<=0)?0:g.a * pow(ratio,g.b); }
float computeAQIApprox(float ppmNH3){ float aqi=(ppmNH3/1000.0f)*100.0f; return (aqi>100)?100:aqi; }

// ---------- CALIBRATION ----------
void doCalibration(){
  Serial.println(">>> Starting Ro calibration... keep sensor in clean air <<<");
  float sum = 0;
  for(int i=0;i<CALIB_SAMPLES;i++){
    float raw = readRawAverage(5,2);
    float v = rawToVoltage(raw);
    float rs = voltageToRs(v);
    sum += rs;
    delay(20);
  }
  float avgRs = sum / CALIB_SAMPLES;
  const float CLEAN_RATIO = 3.6f;
  Ro = avgRs / CLEAN_RATIO;
  calibrated = true;
  Serial.print(">>> Calibration done. Ro = "); Serial.println(Ro,2);
}

// ---------- JSON DATA ----------
String jsonData(){
  float raw = readRawAverage(8,3);
  float v = rawToVoltage(raw);
  float Rs = voltageToRs(v);
  float ratio = Rs / Ro;

  float gasPPM[3];
  for(int i=0;i<GAS_COUNT;i++) gasPPM[i]=ratioToPPM(ratio,curves[i]);
  float aqi=computeAQIApprox(gasPPM[0]);

  // Read DHT every 2 seconds
  static unsigned long lastDHT=0;
  static float temp=0.0, hum=0.0;
  if(millis()-lastDHT>2000){
    float t=dht.readTemperature();
    float h=dht.readHumidity();
    if(!isnan(t)) temp=t;
    if(!isnan(h)) hum=h;
    lastDHT=millis();
  }

  String s="{";
  s+="\"raw\":"+String(raw,1)+",";
  s+="\"voltage\":"+String(v,3)+",";
  s+="\"Rs\":"+String(Rs,2)+",";
  s+="\"Ro\":"+String(Ro,2)+",";
  for(int i=0;i<GAS_COUNT;i++){
    s+="\""+String(curves[i].name)+"\":"+String(gasPPM[i],2);
    if(i<GAS_COUNT-1)s+=",";
  }
  s+=",\"AQI_approx\":"+String(aqi,2);
  s+=",\"Temp\":"+String(temp,1);
  s+=",\"Humidity\":"+String(hum,1);
  s+="}";
  return s;
}

// ---------- WEB HANDLERS ----------
void handleRoot(){
  String page=R"rawliteral(
  <!doctype html>
  <html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>MQ-135 Dashboard</title>
    <style>
      body{font-family:Arial;margin:0;background:#f0f2f5;}
      header, footer{background:#0077cc;color:#fff;padding:12px;text-align:center;}
      header h2, footer h3{margin:0;}
      .container{display:flex;flex-wrap:wrap;justify-content:center;margin:15px;}
      .card{background:#fff;padding:15px;margin:10px;border-radius:10px;box-shadow:0 2px 8px rgba(0,0,0,0.2);width:160px;text-align:center;}
      .label{font-weight:bold;}
      .aqi-good{background:#00c853;color:#fff;}
      .aqi-moderate{background:#ffea00;color:#000;}
      .aqi-bad{background:#d50000;color:#fff;}
    </style>
  </head>
  <body>
    <header><h2>MQ-135 Air Quality Monitor</h2></header>
    <div class="container" id="vals">Loading...</div>
    <footer><h3>ESP32 Dashboard</h3></footer>
    <script>
      async function update(){
        try{
          const r=await fetch('/data');
          const j=await r.json();
          let html='';
          function aqiClass(a){return a<=50?'aqi-good':(a<=75?'aqi-moderate':'aqi-bad');}
          html+='<div class="card"><span class="label">Raw</span><br>'+j.raw+'</div>';
          html+='<div class="card"><span class="label">Voltage</span><br>'+j.voltage.toFixed(3)+' V</div>';
          html+='<div class="card"><span class="label">Rs</span><br>'+j.Rs.toFixed(2)+' Ω</div>';
          html+='<div class="card"><span class="label">Ro</span><br>'+j.Ro.toFixed(2)+' Ω</div>';
          html+='<div class="card"><span class="label">NH3</span><br>'+j["NH3 (ppm)"].toFixed(2)+'</div>';
          html+='<div class="card"><span class="label">CO</span><br>'+j["CO (ppm)"].toFixed(2)+'</div>';
          html+='<div class="card"><span class="label">NOx</span><br>'+j["NOx (ppm)"].toFixed(2)+'</div>';
          html+='<div class="card '+aqiClass(j.AQI_approx)+'"><span class="label">AQI</span><br>'+j.AQI_approx.toFixed(0)+'</div>';
          html+='<div class="card"><span class="label">Temp</span><br>'+j.Temp.toFixed(1)+' °C</div>';
          html+='<div class="card"><span class="label">Humidity</span><br>'+j.Humidity.toFixed(1)+' %</div>';
          document.getElementById('vals').innerHTML=html;
        }catch(e){ document.getElementById('vals').innerText='Error: '+e; }
      }
      setInterval(update,1000);
      update();
    </script>
  </body>
  </html>
  )rawliteral";
  server.send(200,"text/html",page);
}

void handleData(){ server.send(200,"application/json",jsonData()); }

// ---------- SETUP ----------
void setup(){
  Serial.begin(115200);
  analogReadResolution(12);
  #if defined(ARDUINO_ARCH_ESP32)
    analogSetPinAttenuation(SENSOR_PIN, ADC_11db);
  #endif

  startMillis=millis();
  Serial.println(">>> MQ-135 + DHT22 Monitor starting <<<");

  dht.begin();

  #if USE_OLED
    if(!display.begin(SSD1306_SWITCHCAPVCC, OLED_ADDR)){
      Serial.println("SSD1306 allocation failed");
    } else {
      display.clearDisplay();
      display.setTextSize(1);
      display.setTextColor(SSD1306_WHITE);
    }
  #endif

  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID,WIFI_PASS);
  Serial.print("Connecting WiFi");
  unsigned long t0=millis();
  while(WiFi.status()!=WL_CONNECTED && millis()-t0<15000){ Serial.print("."); delay(500); }
  if(WiFi.status()==WL_CONNECTED) Serial.println("\nWiFi connected. IP: "+WiFi.localIP().toString());
  else Serial.println("\nWiFi failed (continue offline)");

  server.on("/",handleRoot);
  server.on("/data",handleData);
  server.begin();

  doCalibration();
}

// ---------- LOOP ----------
void loop(){
  server.handleClient();

  float raw=readRawAverage(10,4);
  float v=rawToVoltage(raw);
  float Rs=voltageToRs(v);
  float ratio=Rs/Ro;

  float gasPPM[3];
  for(int i=0;i<GAS_COUNT;i++) gasPPM[i]=ratioToPPM(ratio,curves[i]);
  float aqi=computeAQIApprox(gasPPM[0]);

  static unsigned long lastDHT=0;
  static float temp=0.0, hum=0.0;
  if(millis()-lastDHT>2000){
    float t=dht.readTemperature();
    float h=dht.readHumidity();
    if(!isnan(t)) temp=t;
    if(!isnan(h)) hum=h;
    lastDHT=millis();
  }

  unsigned long t=(millis()-startMillis)/1000;
  Serial.print(t); Serial.print(",");
  Serial.print(raw); Serial.print(",");
  Serial.print(v,3); Serial.print(",");
  Serial.print(Rs,2); Serial.print(",");
  Serial.print(Ro,2);
  for(int i=0;i<GAS_COUNT;i++){ Serial.print(","); Serial.print(gasPPM[i],2); }
  Serial.print(","); Serial.print(aqi,2);
  Serial.print(","); Serial.print(temp,1); Serial.print(","); Serial.println(hum,1);

  #if USE_OLED
    display.clearDisplay();
    display.setCursor(0,0);
    display.print("T:"); display.print(t); display.print("s AQI:"); display.println(aqi,0);
    display.print("NH3:"); display.println(gasPPM[0],1);
    display.print("CO:"); display.println(gasPPM[1],1);
    display.print("NOx:"); display.println(gasPPM[2],1);
    display.print("Temp:"); display.print(temp,1); display.println("C");
    display.print("Hum:"); display.print(hum,1); display.println("%");
    display.display();
  #endif

  delay(1000);
}