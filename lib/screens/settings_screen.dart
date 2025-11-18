import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _aqiController = TextEditingController();
  final _nh3Controller = TextEditingController();
  final _coController = TextEditingController();
  final _noxController = TextEditingController();
  final _webhookController = TextEditingController();
  final _emailRecipientController = TextEditingController();
  final _smtpHostController = TextEditingController();
  final _smtpPortController = TextEditingController();
  final _smtpUserController = TextEditingController();
  final _smtpPassController = TextEditingController();
  final _smtpFromController = TextEditingController();
  bool _webhookEnabled = false;
  bool _emailEnabled = false;

  final NotificationService _notifier = NotificationService();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _aqiController.text = (prefs.getDouble('threshold_aqi') ?? 80.0).toString();
    _nh3Controller.text = (prefs.getDouble('threshold_nh3') ?? 50.0).toString();
    _coController.text = (prefs.getDouble('threshold_co') ?? 50.0).toString();
    _noxController.text = (prefs.getDouble('threshold_nox') ?? 50.0).toString();
    _webhookController.text = prefs.getString('webhook_url') ?? '';
    _webhookEnabled = prefs.getBool('webhook_enabled') ?? false;
    _emailEnabled = prefs.getBool('email_enabled') ?? false;
    _emailRecipientController.text =
        prefs.getString('email_recipient') ?? 'manibharadwajcr@gmail.com';
    _smtpHostController.text = prefs.getString('smtp_host') ?? '';
    _smtpPortController.text = (prefs.getInt('smtp_port') ?? 587).toString();
    _smtpUserController.text = prefs.getString('smtp_user') ?? '';
    _smtpPassController.text = prefs.getString('smtp_pass') ?? '';
    _smtpFromController.text =
        prefs.getString('smtp_from') ?? prefs.getString('smtp_user') ?? '';
    setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setDouble(
        'threshold_aqi', double.tryParse(_aqiController.text) ?? 80.0);
    prefs.setDouble(
        'threshold_nh3', double.tryParse(_nh3Controller.text) ?? 50.0);
    prefs.setDouble(
        'threshold_co', double.tryParse(_coController.text) ?? 50.0);
    prefs.setDouble(
        'threshold_nox', double.tryParse(_noxController.text) ?? 50.0);
    prefs.setString('webhook_url', _webhookController.text.trim());
    prefs.setBool('webhook_enabled', _webhookEnabled);
    prefs.setBool('email_enabled', _emailEnabled);
    prefs.setString('email_recipient', _emailRecipientController.text.trim());
    prefs.setString('smtp_host', _smtpHostController.text.trim());
    prefs.setInt('smtp_port', int.tryParse(_smtpPortController.text) ?? 587);
    prefs.setString('smtp_user', _smtpUserController.text.trim());
    prefs.setString('smtp_pass', _smtpPassController.text);
    prefs.setString('smtp_from', _smtpFromController.text.trim());
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Settings saved')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Alert Thresholds',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _buildNumberField('AQI Threshold', _aqiController),
        const SizedBox(height: 8),
        _buildNumberField('NH3 Threshold (ppm)', _nh3Controller),
        const SizedBox(height: 8),
        _buildNumberField('CO Threshold (ppm)', _coController),
        const SizedBox(height: 8),
        _buildNumberField('NOx Threshold (ppm)', _noxController),
        const SizedBox(height: 16),
        const Text('Webhook / Email',
            style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(
            controller: _webhookController,
            decoration: const InputDecoration(labelText: 'Webhook URL (POST)')),
        SwitchListTile(
          title: const Text('Enable webhook POST on alert'),
          value: _webhookEnabled,
          onChanged: (v) => setState(() => _webhookEnabled = v),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _emailRecipientController,
            decoration:
                const InputDecoration(labelText: 'Alert Email Recipient')),
        SwitchListTile(
          title: const Text('Enable email alerts (SMTP)'),
          value: _emailEnabled,
          onChanged: (v) => setState(() => _emailEnabled = v),
        ),
        const SizedBox(height: 8),
        TextField(
            controller: _smtpHostController,
            decoration: const InputDecoration(labelText: 'SMTP Host')),
        const SizedBox(height: 8),
        TextField(
            controller: _smtpPortController,
            decoration: const InputDecoration(labelText: 'SMTP Port')),
        const SizedBox(height: 8),
        TextField(
            controller: _smtpUserController,
            decoration: const InputDecoration(labelText: 'SMTP Username')),
        const SizedBox(height: 8),
        TextField(
            controller: _smtpPassController,
            decoration: const InputDecoration(labelText: 'SMTP Password'),
            obscureText: true),
        const SizedBox(height: 8),
        TextField(
            controller: _smtpFromController,
            decoration:
                const InputDecoration(labelText: 'From Email (optional)')),
        const SizedBox(height: 12),
        ElevatedButton.icon(
            onPressed: () async {
              final payload = {
                'test': 'MQ-135 test alert',
                'time': DateTime.now().toIso8601String()
              };
              await _notifier.sendEmail(payload, subject: 'MQ-135 Test Email');
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Test email sent (may take a few seconds)')));
            },
            icon: const Icon(Icons.send),
            label: const Text('Send Test Email')),
        const SizedBox(height: 16),
        ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('Save')),
      ]),
    );
  }

  Widget _buildNumberField(String label, TextEditingController c) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.numberWithOptions(decimal: true),
      decoration:
          InputDecoration(labelText: label, border: const OutlineInputBorder()),
    );
  }

  @override
  void dispose() {
    _aqiController.dispose();
    _nh3Controller.dispose();
    _coController.dispose();
    _noxController.dispose();
    _webhookController.dispose();
    super.dispose();
  }
}
