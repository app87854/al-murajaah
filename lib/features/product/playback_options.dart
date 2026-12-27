import 'package:flutter/material.dart';

import '../../core/arabic_count.dart';
import '../../core/audio/session_spec.dart';

class PlaybackOptions extends StatefulWidget {
  const PlaybackOptions({
    super.key,
    required this.spec,
    required this.active,
    required this.sleepLabel,
    required this.finishCurrentPass,
    required this.canSleep,
    required this.onSleep,
  });
  final SessionSpec spec;
  final bool active, finishCurrentPass, canSleep;
  final String sleepLabel;
  final Future<void> Function(int minutes, bool finishPass) onSleep;
  @override
  State<PlaybackOptions> createState() => _PlaybackOptionsState();
}

class _PlaybackOptionsState extends State<PlaybackOptions> {
  late double speed = widget.spec.speed;
  late int gap = widget.spec.gapMs;
  late bool finish = widget.finishCurrentPass;
  late String sleep = widget.sleepLabel;
  bool changingTimer = false;
  String? error;
  Future<void> _timer(int minutes) async {
    setState(() {
      changingTimer = true;
      error = null;
    });
    try {
      await widget.onSleep(minutes, finish);
      if (mounted) {
        setState(
          () => sleep = minutes == 0
              ? 'متوقف'
              : minutes == -1
              ? 'بعد هذه المرة'
              : arabicMinutes(minutes),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'تعذّر تغيير مؤقّت النوم. حاول مرة أخرى.');
      }
    } finally {
      if (mounted) setState(() => changingTimer = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'خيارات التشغيل',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              widget.active
                  ? 'تحافظ السرعة على مرة التشغيل الحالية وموضعك. أما تغيير الفاصل فيبدأ سلسلة جديدة من المرة الأولى.'
                  : 'تغيّر الخيارات هذه المسودة المعروضة. ويبدأ تشغيلها عند الضغط على «تشغيل».',
            ),
            const SizedBox(height: 16),
            const Text('سرعة التشغيل'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final rate in <double>{
                  .75,
                  .9,
                  1,
                  1.25,
                  1.50,
                  1.85,
                  2.00,
                  2.20,
                  speed,
                }.toList()..sort())
                  ChoiceChip(
                    label: Text('${rate.toStringAsFixed(2)}×'),
                    selected: speed == rate,
                    onSelected: (_) => setState(() => speed = rate),
                  ),
              ],
            ),
            if (widget.spec.isPassage) ...[
              const SizedBox(height: 12),
              const Text('الفاصل بين مرات التشغيل'),
              Wrap(
                spacing: 8,
                children: [
                  for (final ms in [0, 2000, 5000, 10000])
                    ChoiceChip(
                      label: Text('${ms ~/ 1000} ث'),
                      selected: gap == ms,
                      onSelected: (_) => setState(() => gap = ms),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                FocusScope.of(context).unfocus();
                Navigator.pop(
                  context,
                  widget.spec.withOptions(speed: speed, gapMs: gap),
                );
              },
              child: const Text('تطبيق السرعة والفاصل'),
            ),
            if (widget.active && widget.canSleep) ...[
              const Divider(height: 32),
              Text('مؤقّت النوم · الصوت النشط: $sleep'),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final m in [0, 15, 30, 60, -1])
                    OutlinedButton(
                      onPressed: !widget.canSleep || changingTimer
                          ? null
                          : () => _timer(m),
                      child: Text(
                        m == 0
                            ? 'متوقف'
                            : m == -1
                            ? 'بعد هذه المرة'
                            : arabicMinutes(m),
                      ),
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إنهاء المرة الحالية عند انتهاء المؤقّت'),
                subtitle: const Text(
                  'عند إيقافه، يتوقف التشغيل مؤقتًا فور انتهاء المؤقّت. وينطبق هذا عند اختيار مدة زمنية.',
                ),
                value: finish,
                onChanged: changingTimer
                    ? null
                    : (v) => setState(() => finish = v),
              ),
            ],
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
  );
}
