import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/sensor_data.dart';

class SensorService {
  final String baseUrl;
  final Duration timeout;

  SensorService({
    this.baseUrl = 'http://192.168.1.105', // Update with your ESP32 IP
    this.timeout = const Duration(seconds: 10),
  });

  Future<SensorData> fetchSensorData() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/data'))
          .timeout(timeout, onTimeout: () {
        throw Exception('Connection timeout');
      });

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
        return SensorData.fromJson(jsonData);
      } else {
        throw Exception('Failed to fetch sensor data: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error fetching sensor data: $e');
    }
  }

  Future<bool> testConnection() async {
    try {
      final response = await http
          .get(Uri.parse(baseUrl))
          .timeout(const Duration(seconds: 5), onTimeout: () {
        throw Exception('Connection timeout');
      });
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
