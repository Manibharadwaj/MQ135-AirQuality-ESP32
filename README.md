# MQ-135 Monitor Flutter App

Real-time air quality monitoring dashboard for ESP32 with MQ-135 + DHT22 sensors.

## Features

- **Live Dashboard**: Real-time sensor readings with auto-refresh
- **Air Quality Index (AQI)**: Visual gauge with status indicators
- **Gas Monitoring**: Track NH3, CO, and NOx levels
- **Environmental Data**: Temperature and humidity tracking
- **High AQI Alerts**: Visual warning when air quality is poor
- **Data History**: Aggregated statistics (averages, max values)
- **Technical Details**: Advanced sensor metrics (voltage, resistance)
- **Responsive UI**: Optimized for mobile and tablet devices
- **Dark Mode Support**: Automatic theme switching

## Setup

### Prerequisites

- Flutter SDK (>=2.19.0)
- ESP32 running the MQ-135 firmware
- Devices on the same WiFi network

### Installation

1. Clone or extract the project:
```bash
cd mq135_flutter_app
```

2. Install dependencies:
```bash
flutter pub get
```

3. Connect your Flutter-capable device or simulator

4. Configure ESP32 IP address in `lib/services/sensor_service.dart`:
```dart
SensorService(baseUrl: 'http://YOUR_ESP32_IP')
```

5. Run the app:
```bash
flutter run
```

## Project Structure

```
lib/
├── main.dart                 # App entry point
├── screens/
│   └── dashboard_screen.dart # Main monitoring dashboard
├── services/
│   └── sensor_service.dart   # ESP32 API communication
├── models/
│   └── sensor_data.dart      # Data model
├── widgets/
│   ├── sensor_card.dart      # Card component for metrics
│   └── aqi_gauge_chart.dart  # AQI gauge visualization
└── providers/
    └── data_history_provider.dart  # State management for data history
```

## Configuration

### ESP32 Connection

The app connects to the ESP32 via HTTP at the `/data` endpoint. 

1. Upload the provided ESP32 code to your board
2. Check the Serial Monitor to find the assigned IP address
3. Update the IP address in `lib/services/sensor_service.dart`:

**File**: `lib/services/sensor_service.dart`
```dart
SensorService(baseUrl: 'http://YOUR_ESP32_IP_HERE')
```

Example:
```dart
SensorService(baseUrl: 'http://192.168.0.145')
```

### Refresh Interval

Default: 2 seconds

To change, modify in `lib/screens/dashboard_screen.dart`:
```dart
Future.delayed(const Duration(seconds: 2), () {
  // Adjust duration here
});
```

## API Endpoint

The app expects JSON from `http://<ESP32_IP>/data`:

```json
{
  "raw": 1234.5,
  "voltage": 1.234,
  "Rs": 5000.0,
  "Ro": 10000.0,
  "NH3 (ppm)": 12.34,
  "CO (ppm)": 5.67,
  "NOx (ppm)": 8.90,
  "AQI_approx": 45.2,
  "Temp": 25.5,
  "Humidity": 60.3
}
```

## Features Explained

### AQI Gauge
- **Green (0-30)**: Good air quality
- **Yellow (30-50)**: Moderate air quality
- **Orange (50-80)**: Poor air quality
- **Red (80+)**: Very poor air quality (Alert triggered)

### Gas Levels
- **NH3 (Ammonia)**: ppm units
- **CO (Carbon Monoxide)**: ppm units
- **NOx (Nitrogen Oxides)**: ppm units

### Data History
- Stores last 100 readings
- Calculates running averages
- Tracks min/max values

## Troubleshooting

### "Device Offline" Error
- Verify ESP32 is powered and running the firmware
- Check WiFi connection on both devices
- Ensure correct IP address in `sensor_service.dart`
- Try pinging the ESP32 from your phone's network

### No Data Updates
- Check network connectivity
- Verify `/data` endpoint returns valid JSON
- Increase timeout duration in `sensor_service.dart` if network is slow

### High CPU Usage
- Reduce update frequency (increase delay in `dashboard_screen.dart`)
- Limit data history size in `data_history_provider.dart`

## Dependencies

- `http`: HTTP client for API calls
- `fl_chart`: Chart visualization library
- `intl`: Internationalization for date formatting
- `google_fonts`: Custom typography

## Building for Production

### Android:
```bash
flutter build apk --release
```

### iOS:
```bash
flutter build ios --release
```

## License

MIT License - Use freely with proper attribution

## Support

For issues or questions about the MQ-135 sensor firmware, refer to the ESP32 code documentation.
# MQ135-AirQuality-ESP32
