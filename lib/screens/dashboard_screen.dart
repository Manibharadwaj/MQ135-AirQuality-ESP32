import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/sensor_data.dart';
import '../services/sensor_service.dart';
import '../widgets/sensor_card.dart';
import '../widgets/aqi_gauge_chart.dart';
import '../providers/data_history_provider.dart';
import '../services/notification_service.dart';
import 'settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late SensorService _sensorService;
  late DataHistoryProvider _historyProvider;
  SensorData? _currentData;
  bool _isConnected = false;
  String _errorMessage = '';
  final NotificationService _notifier = NotificationService();

  // thresholds
  double _thAqi = 80.0;
  double _thNh3 = 50.0;
  double _thCo = 50.0;
  double _thNox = 50.0;

  // track whether alert has been sent (to avoid spamming)
  final Map<String, bool> _alertState = {};

  @override
  void initState() {
    super.initState();
    _sensorService = SensorService();
    _historyProvider = DataHistoryProvider();
    _notifier.init();
    _loadThresholds();
    _checkConnection();
    _fetchData();
    _startPeriodicUpdates();
  }

  Future<void> _loadThresholds() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _thAqi = prefs.getDouble('threshold_aqi') ?? 80.0;
      _thNh3 = prefs.getDouble('threshold_nh3') ?? 50.0;
      _thCo = prefs.getDouble('threshold_co') ?? 50.0;
      _thNox = prefs.getDouble('threshold_nox') ?? 50.0;
    });
  }

  Future<void> _checkConnection() async {
    final connected = await _sensorService.testConnection();
    setState(() {
      _isConnected = connected;
    });
  }

  Future<void> _fetchData() async {
    setState(() {
      _errorMessage = '';
    });

    try {
      final data = await _sensorService.fetchSensorData();
      setState(() {
        _currentData = data;
        _historyProvider.addReading(data);
        _isConnected = true;
        _errorMessage = '';
      });
      _checkAlerts(data);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isConnected = false;
      });
    }
  }

  void _checkAlerts(SensorData data) async {
    // AQI
    final prefs = await SharedPreferences.getInstance();
    final aqiThresh = prefs.getDouble('threshold_aqi') ?? _thAqi;
    final nh3Thresh = prefs.getDouble('threshold_nh3') ?? _thNh3;
    final coThresh = prefs.getDouble('threshold_co') ?? _thCo;
    final noxThresh = prefs.getDouble('threshold_nox') ?? _thNox;

    void handle(String key, double value, double thresh, String label) async {
      final exceeded = value >= thresh;
      final prev = _alertState[key] ?? false;
      if (exceeded && !prev) {
        _alertState[key] = true;
        final title = 'MQ-135 Alert: $label';
        final body =
            '$label exceeded threshold: ${value.toStringAsFixed(1)} (thresh $thresh)';
        await _notifier.showNotification(title: title, body: body);
        await _notifier.sendWebhook({
          'alert': label,
          'value': value,
          'threshold': thresh,
          'timestamp': DateTime.now().toIso8601String(),
          'sensor': data.toJson(),
        });
      } else if (!exceeded && prev) {
        // reset state
        _alertState[key] = false;
      }
    }

    handle('AQI', data.aqiApprox, aqiThresh, 'AQI');
    handle('NH3', data.nh3, nh3Thresh, 'NH3');
    handle('CO', data.co, coThresh, 'CO');
    handle('NOx', data.nox, noxThresh, 'NOx');
  }

  void _startPeriodicUpdates() {
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        _fetchData().then((_) {
          _startPeriodicUpdates();
        }).catchError((_) {
          _startPeriodicUpdates();
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MQ-135 Monitor'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_active),
            tooltip: 'Send Test Alert',
            onPressed: () async {
              final payload = {
                'test': 'manual',
                'time': DateTime.now().toIso8601String(),
                'info': 'Manual test alert from app',
              };
              // Show local notification
              await _notifier.showNotification(
                  title: 'Test Alert',
                  body: 'Manual test at ${DateTime.now().toLocal()}');
              // Try webhook and email
              await _notifier.sendWebhook(payload);
              await _notifier.sendEmail(payload,
                  subject: 'MQ-135 Manual Test Email');
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content:
                      Text('Test alert triggered (check logs for status)')));
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () async {
              await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()));
              _loadThresholds();
            },
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Align(
              alignment: Alignment.center,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: _isConnected ? Colors.green : Colors.grey.shade600,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isConnected ? Icons.check_circle : Icons.cloud_off,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _isConnected ? 'Online' : 'Offline',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchData,
        child: _buildBody(),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _fetchData,
        tooltip: 'Refresh',
        child: const Icon(Icons.refresh),
      ),
    );
  }

  Widget _buildBody() {
    if (!_isConnected && _currentData == null) {
      return Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.cloud_off, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'Device Offline',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'ESP32 not reachable at 192.168.1.105\n\nChecklist:\n• ESP32 is powered on\n• WiFi is connected (check Serial Monitor)\n• Both devices on same WiFi network\n• IP address is correct',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (_errorMessage.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200)),
                      child: Text(_errorMessage,
                          style: TextStyle(
                              color: Colors.red.shade700, fontSize: 12),
                          textAlign: TextAlign.center))
                ],
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _checkConnection,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry Connection'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_currentData == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // High AQI Alert
        if (_currentData!.isHighAQI)
          Card(
            color: Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.warning, color: Colors.red, size: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Air Quality Alert',
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(color: Colors.red),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'High AQI detected: ${_currentData!.aqiApprox.toStringAsFixed(1)}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),

        // AQI Gauge
        AQIGaugeChart(aqi: _currentData!.aqiApprox),
        const SizedBox(height: 24),

        // Main Metrics Grid
        Text(
          'Gas Levels',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.9,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            SensorCard(
              label: 'NH3',
              value: _currentData!.nh3.toStringAsFixed(1),
              unit: 'ppm',
              icon: Icons.air,
              color: Colors.blue,
            ),
            SensorCard(
              label: 'CO',
              value: _currentData!.co.toStringAsFixed(1),
              unit: 'ppm',
              icon: Icons.blur_on,
              color: Colors.purple,
            ),
            SensorCard(
              label: 'NOx',
              value: _currentData!.nox.toStringAsFixed(1),
              unit: 'ppm',
              icon: Icons.cloud,
              color: Colors.orange,
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Environmental Conditions
        Text(
          'Environmental',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.1,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            SensorCard(
              label: 'Temperature',
              value: _currentData!.temp.toStringAsFixed(1),
              unit: '°C',
              icon: Icons.thermostat,
              color: Colors.red,
            ),
            SensorCard(
              label: 'Humidity',
              value: _currentData!.humidity.toStringAsFixed(1),
              unit: '%',
              icon: Icons.opacity,
              color: Colors.cyan,
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Technical Details
        Text(
          'Technical Details',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow(
                    'Raw ADC', _currentData!.raw.toStringAsFixed(1)),
                _buildDetailRow(
                    'Voltage', '${_currentData!.voltage.toStringAsFixed(3)} V'),
                _buildDetailRow('Rs', _currentData!.rs.toStringAsFixed(2)),
                _buildDetailRow('Ro', _currentData!.ro.toStringAsFixed(2)),
                _buildDetailRow(
                  'Last Update',
                  DateFormat('HH:mm:ss').format(_currentData!.timestamp),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Statistics
        if (_historyProvider.history.isNotEmpty) ...[
          Text(
            'Statistics',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            children: [
              _buildStatCard(
                'Avg AQI',
                _historyProvider.getAverageAQI().toStringAsFixed(1),
                Colors.blue,
              ),
              _buildStatCard(
                'Max AQI',
                _historyProvider.getMaxAQI().toStringAsFixed(1),
                Colors.red,
              ),
              _buildStatCard(
                'Avg Temp',
                '${_historyProvider.getAverageTemp().toStringAsFixed(1)}°C',
                Colors.orange,
              ),
              _buildStatCard(
                'Avg Humidity',
                '${_historyProvider.getAverageHumidity().toStringAsFixed(1)}%',
                Colors.cyan,
              ),
            ],
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text(value,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Card(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [color.withOpacity(0.1), Colors.transparent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 8),
              Text(value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.bold,
                      )),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _historyProvider.dispose();
    super.dispose();
  }
}
