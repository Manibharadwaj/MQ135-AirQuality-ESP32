import 'package:flutter/material.dart';
import '../models/sensor_data.dart';

class DataHistoryProvider extends ChangeNotifier {
  final List<SensorData> _history = [];
  static const int maxHistorySize = 100;

  List<SensorData> get history => _history;

  void addReading(SensorData data) {
    _history.add(data);
    if (_history.length > maxHistorySize) {
      _history.removeAt(0);
    }
    notifyListeners();
  }

  void clear() {
    _history.clear();
    notifyListeners();
  }

  double getAverageAQI() {
    if (_history.isEmpty) return 0;
    final sum = _history.fold<double>(0, (prev, curr) => prev + curr.aqiApprox);
    return sum / _history.length;
  }

  double getAverageTemp() {
    if (_history.isEmpty) return 0;
    final sum = _history.fold<double>(0, (prev, curr) => prev + curr.temp);
    return sum / _history.length;
  }

  double getAverageHumidity() {
    if (_history.isEmpty) return 0;
    final sum = _history.fold<double>(0, (prev, curr) => prev + curr.humidity);
    return sum / _history.length;
  }

  double getMaxAQI() {
    if (_history.isEmpty) return 0;
    return _history.map((e) => e.aqiApprox).reduce((a, b) => a > b ? a : b);
  }

  double getMinAQI() {
    if (_history.isEmpty) return 0;
    return _history.map((e) => e.aqiApprox).reduce((a, b) => a < b ? a : b);
  }
}
