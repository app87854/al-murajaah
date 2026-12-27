import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'arabic_name.dart';
import 'themed_app.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = theme.brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final mode = AppearanceScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('المظهر')),
      body: SafeArea(
        child: ListView(
          key: const ValueKey('appearance-content'),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'مساحة هادئة للمراجعة',
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'فيروزي وكحلي عميق وقليل من الدفء. اختر كيف تبدو «المراجعة» على هاتفك.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final choice in ThemeMode.values)
                          ChoiceChip(
                            label: Text(switch (choice) {
                              ThemeMode.system => 'النظام',
                              ThemeMode.light => 'الفاتح',
                              ThemeMode.dark => 'الداكن',
                            }),
                            selected: mode.value == choice,
                            onSelected: mode.saving
                                ? null
                                : (_) => mode.select(choice),
                          ),
                      ],
                    ),
                    if (mode.saving)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('جارٍ حفظ المظهر…'),
                      ),
                    if (mode.saveError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'تعذّر حفظ المظهر. احتُفظ باختيارك السابق. حاول مجددًا.',
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Card(
                      color: palette.atmosphere,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.auto_stories_rounded,
                              size: 32,
                              color: colors.primary,
                            ),
                            const SizedBox(height: 16),
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: colors.secondary,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'المراجعة',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'استمع. كرّر. عُد.',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 16),
                            const _StatusLabel(
                              label: 'جاهز للمراجعة',
                              icon: Icons.check_circle_outline,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'مقروء بتصميمه',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'مراجعتك التالية',
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'عناوين واضحة وقراءة مريحة في كلا المظهرين.',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'تبقى التفاصيل المساندة أهدأ، مع بقائها مقروءة.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const Divider(height: 32),
                            Text(
                              'هذه أمثلة على المظهر. تظل عناصر التحكم في التشغيل في شاشة الصوت.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('الأسماء العربية', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'معاينة خط أسماء السور',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 16),
                            for (final example in const [
                              ('الفاتحة', 'Al-Fatihah'),
                              ('التوبة', 'At-Tawbah'),
                              ('الهمزة', 'Al-Humazah'),
                            ]) ...[
                              ArabicName(example.$1),
                              Text(
                                example.$2,
                                style: theme.textTheme.bodyLarge,
                              ),
                              const SizedBox(height: 16),
                            ],
                            TextButton(
                              onPressed: () => showLicensePage(
                                context: context,
                                applicationName: 'المراجعة',
                              ),
                              child: const Text('تراخيص الخطوط والبرمجيات'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('عناصر التحكم', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('العودة إلى الصوت'),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const OutlinedButton(
                          onPressed: null,
                          child: Text('غير متاح'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const TextField(
                      decoration: InputDecoration(
                        labelText: 'اسم مقطع المعاينة',
                        hintText: 'اسم لمراجعتك',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: const [
                        _StatusLabel(
                          label: 'تم التنزيل',
                          icon: Icons.download_done,
                        ),
                        _StatusLabel(label: 'دون اتصال', icon: Icons.wifi_off),
                        _StatusLabel(
                          label: 'جارٍ التخزين المؤقت',
                          icon: Icons.hourglass_top,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.errorContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: colors.onErrorContainer,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'مثال على خطأ: تعذّر إتمام التنزيل. ما يزال مقطعك المحفوظ متاحًا.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'راجع حجم النص والتباين وأهداف اللمس. تستخدم هذه المعاينة خلفية ثابتة؛ ولا تعمل أي حركة شفقية.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: colors.primary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(label, style: TextStyle(color: colors.onSurface)),
          ),
        ],
      ),
    );
  }
}
