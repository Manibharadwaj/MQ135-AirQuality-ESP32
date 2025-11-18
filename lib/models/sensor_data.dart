class SensorData {
  final double raw;
  final double voltage;
  final double rs;
  final double ro;
  final double nh3;
  final double co;
  final double nox;
  final double aqiApprox;
  final double temp;
  final double humidity;
  final DateTime timestamp;

  SensorData({
    required this.raw,
    required this.voltage,
    required this.rs,
    required this.ro,
    required this.nh3,
    required this.co,
    required this.nox,
    required this.aqiApprox,
    required this.temp,
    required this.humidity,
    required this.timestamp,
  });

  factory SensorData.fromJson(Map<String, dynamic> json) {
    return SensorData(
      raw: (json['raw'] as num).toDouble(),
      voltage: (json['voltage'] as num).toDouble(),
      rs: (json['Rs'] as num).toDouble(),
      ro: (json['Ro'] as num).toDouble(),
      nh3: (json['NH3 (ppm)'] as num).toDouble(),
      co: (json['CO (ppm)'] as num).toDouble(),
      nox: (json['NOx (ppm)'] as num).toDouble(),
      aqiApprox: (json['AQI_approx'] as num).toDouble(),
      temp: (json['Temp'] as num).toDouble(),
      humidity: (json['Humidity'] as num).toDouble(),
      timestamp: DateTime.now(),
    );
  }

  bool get isHighAQI => aqiApprox >= 80.0;

  Map<String, dynamic> toJson() {
    return {
      'raw': raw,
      'voltage': voltage,
      'rs': rs,
      'ro': ro,
      'nh3': nh3,
      'co': co,
      'nox': nox,
      'aqi_approx': aqiApprox,
      'temp': temp,
      'humidity': humidity,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}
