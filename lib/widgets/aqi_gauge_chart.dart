import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

class AQIGaugeChart extends StatelessWidget {
  final double aqi;
  final double maxAQI;

  const AQIGaugeChart({
    Key? key,
    required this.aqi,
    this.maxAQI = 100,
  }) : super(key: key);

  Color getAQIColor() {
    if (aqi < 30) return Colors.green;
    if (aqi < 50) return Colors.yellow;
    if (aqi < 80) return Colors.orange;
    return Colors.red;
  }

  String getAQIStatus() {
    if (aqi < 30) return 'Good';
    if (aqi < 50) return 'Moderate';
    if (aqi < 80) return 'Poor';
    return 'Very Poor';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Air Quality Index',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 200,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Background gauge
                  CustomPaint(
                    painter: GaugePainter(
                      percentage: 1.0,
                      color: Colors.grey.shade300,
                    ),
                    size: const Size(200, 120),
                  ),
                  // Progress gauge
                  CustomPaint(
                    painter: GaugePainter(
                      percentage: (aqi / maxAQI).clamp(0, 1),
                      color: getAQIColor(),
                    ),
                    size: const Size(200, 120),
                  ),
                  // Center text
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        aqi.toStringAsFixed(1),
                        style:
                            Theme.of(context).textTheme.displaySmall?.copyWith(
                                  color: getAQIColor(),
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      Text(
                        getAQIStatus(),
                        style: Theme.of(context)
                            .textTheme
                            .labelLarge
                            ?.copyWith(color: getAQIColor()),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Legend
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildLegendItem('Good', Colors.green, '0-30'),
                _buildLegendItem('Moderate', Colors.yellow, '30-50'),
                _buildLegendItem('Poor', Colors.orange, '50-80'),
                _buildLegendItem('Bad', Colors.red, '80+'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color, String range) {
    return Column(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 10)),
        Text(range, style: const TextStyle(fontSize: 8)),
      ],
    );
  }
}

class GaugePainter extends CustomPainter {
  final double percentage;
  final Color color;

  GaugePainter({required this.percentage, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width / 2, size.height);
    final radius = size.width / 2;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      3.14159,
      3.14159 * percentage,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(GaugePainter oldDelegate) {
    return oldDelegate.percentage != percentage || oldDelegate.color != color;
  }
}
