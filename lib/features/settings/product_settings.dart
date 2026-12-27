import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/arabic_count.dart';
import '../../core/database/app_database.dart';
import '../../core/theme/product_components.dart';
import '../../core/theme/home_text_controller.dart';
import '../activity/listening_recorder.dart';
import '../backup/backup_screen.dart';
import '../backup/metadata_backup.dart';
import '../../core/audio/prototype_handler.dart';
import '../support/developer_screen.dart';
import '../support/feedback_screen.dart';
import '../support/support_store.dart';
import '../support/credits_screen.dart';
import '../support/about_screen.dart';
import '../../core/audio/recording_source.dart';

class ProductSettings extends StatefulWidget {
  const ProductSettings({
    super.key,
    required this.db,
    required this.downloaded,
    this.listening,
    this.onImported,
    this.catalogWarning,
    this.handler,
    this.supportStore,
    this.openRecording,
    this.homeText,
  });
  final AppDatabase db;
  final VoidCallback downloaded;
  final ListeningRecorder? listening;
  final Future<void> Function()? onImported;
  final String? catalogWarning;
  final PrototypeHandler? handler;
  final SupportStore? supportStore;
  final void Function(RecordingSource, bool playNow)? openRecording;
  final HomeTextController? homeText;
  @override
  State<ProductSettings> createState() => _ProductSettingsState();
}

class _ProductSettingsState extends State<ProductSettings> {
  late final _settings = widget.db.select(widget.db.appSettings).watchSingle();
  late final _storage = widget.db
      .select(widget.db.downloads)
      .watch()
      .map(
        (rows) => rows
            .where((d) => d.state == 'verified')
            .fold<int>(0, (sum, d) => sum + d.receivedBytes),
      )
      .distinct();
  bool _saving = false;
  String? _error;
  Future<void> _save(String column, Object value) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.db.customStatement(
        'UPDATE app_settings SET $column=?,updated_utc_ms=? WHERE id=1',
        [value, DateTime.now().toUtc().millisecondsSinceEpoch],
      );
      widget.db.markTablesUpdated([widget.db.appSettings]);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'تعذّر حفظ الإعداد. بقي اختيارك السابق كما هو.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _information(String title, String message) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      scrollable: true,
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إغلاق'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الإعدادات')),
    body: StreamBuilder(
      stream: _settings,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('الإعدادات غير متاحة. أعد الفتح للمحاولة مرة أخرى.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final settings = snapshot.data!;
        final minutes = settings.dailyGoalMs ~/ 60000;
        final showSwitchIcons =
            MediaQuery.textScalerOf(context).scale(16) <= 22;
        return SafeArea(
          top: false,
          child: ListView(
            padding: AppSpace.page,
            children: [
              if (widget.catalogWarning != null) Text(widget.catalogWarning!),
              if (_error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              SettingsGroup(
                'المظهر',
                children: [
                  ListTile(
                    leading: const Icon(Icons.palette_outlined),
                    title: const Text('السمة'),
                    subtitle: Text(switch (settings.theme) {
                      'dark' => 'داكنة',
                      'light' => 'فاتحة',
                      _ => 'حسب إعداد النظام',
                    }),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/appearance'),
                  ),
                  SwitchListTile(
                    secondary: showSwitchIcons
                        ? const Icon(Icons.translate_rounded)
                        : null,
                    title: const Text('نص بديل في الشاشة الرئيسية'),
                    value: settings.alternateHomeText == 1,
                    onChanged: _saving
                        ? null
                        : (value) async {
                            final homeText = widget.homeText;
                            if (homeText == null) {
                              await _save('alternate_home_text', value ? 1 : 0);
                              return;
                            }
                            setState(() {
                              _saving = true;
                              _error = null;
                            });
                            try {
                              await homeText.setAlternating(value);
                            } catch (_) {
                              if (mounted) {
                                setState(
                                  () => _error = 'تعذّر حفظ الإعداد. بقي اختيارك السابق كما هو.',
                                );
                              }
                            } finally {
                              if (mounted) setState(() => _saving = false);
                            }
                          },
                  ),
                  SwitchListTile(
                    secondary: showSwitchIcons
                        ? const Icon(Icons.motion_photos_paused_outlined)
                        : null,
                    title: const Text('تقليل الحركة'),
                    subtitle: const Text('إبقاء الحركة التزيينية ثابتة'),
                    value: settings.reducedMotion == 1,
                    onChanged: _saving
                        ? null
                        : (value) => _save('reduced_motion', value ? 1 : 0),
                  ),
                  SwitchListTile(
                    secondary: showSwitchIcons
                        ? const Icon(Icons.blur_on_rounded)
                        : null,
                    title: const Text('خلفية الشفق'),
                    subtitle: const Text('لون هادئ في المشغّل'),
                    value: settings.auroraEnabled == 1,
                    onChanged: _saving
                        ? null
                        : (value) => _save('aurora_enabled', value ? 1 : 0),
                  ),
                ],
              ),
              SettingsGroup(
                'الاستماع',
                children: [
                  ListTile(
                    leading: const Icon(Icons.timelapse_rounded),
                    title: const Text('الحد الأدنى لإنجاز الهدف'),
                    subtitle: Text(minutes == 0 ? 'متوقف' : arabicMinutes(minutes)),
                    trailing: const Icon(Icons.expand_more_rounded),
                    onTap: _saving
                        ? null
                        : () async {
                            final value = await showAppChoices<int>(
                              context: context,
                              title: 'الحد الأدنى لإنجاز الهدف',
                              value: minutes,
                              options: {
                                for (final option in {
                                  ...[0, 1, 5, 10, 15, 30, 60],
                                  minutes,
                                }.toList()..sort())
                                  option: option == 0 ? 'متوقف' : arabicMinutes(option),
                              },
                            );
                            if (value != null && mounted) {
                              await _save('daily_goal_ms', value * 60000);
                            }
                          },
                  ),
                ],
              ),
              SettingsGroup(
                'التنزيلات والتخزين',
                children: [
                  SwitchListTile(
                    secondary: showSwitchIcons
                        ? const Icon(Icons.wifi_rounded)
                        : null,
                    title: const Text('التنزيل عبر Wi-Fi فقط'),
                    subtitle: const Text('ينطبق على التنزيلات الجديدة'),
                    value: settings.networkPolicy == 'wifi',
                    onChanged: _saving
                        ? null
                        : (value) =>
                              _save('network_policy', value ? 'wifi' : 'any'),
                  ),
                  StreamBuilder(
                    stream: _storage,
                    builder: (context, storage) => ListTile(
                      leading: const Icon(Icons.download_done_rounded),
                      title: const Text('التسجيلات المنزّلة'),
                      subtitle: Text(
                        storage.hasError
                            ? 'معلومات التخزين غير متاحة'
                            : '${((storage.data ?? 0) / 1048576).toStringAsFixed(1)} ميغابايت على هذا الجهاز',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.downloaded,
                    ),
                  ),
                ],
              ),
              SettingsGroup(
                'النسخ الاحتياطي والبيانات',
                children: [
                  ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined),
                    title: const Text('النسخ الاحتياطي والاستعادة'),
                    subtitle: const Text(
                      'المقاطع والمفضلة والنشاط · دون الصوت',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => BackupScreen(
                          backup: MetadataBackup(widget.db),
                          listening: widget.listening,
                          onImported: widget.onImported,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SettingsGroup(
                'حول التطبيق والدعم',
                children: [
                  ListTile(
                    leading: const Icon(Icons.send_outlined),
                    title: const Text('إرسال ملاحظات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            FeedbackScreen(store: widget.supportStore),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.code_rounded),
                    title: const Text('المطوّر'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DeveloperScreen(
                          handler: widget.handler,
                          store: widget.supportStore,
                          openRecording: widget.openRecording,
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.record_voice_over_outlined),
                    title: const Text('حقوق التسجيل'),
                    subtitle: const Text('محمد بوكار زارامي · رواية حفص'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CreditsScreen(),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('الخصوصية والمساعدة'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _information(
                      'الخصوصية والمساعدة',
                      'لا حاجة إلى حساب أو ميكروفون أو جهات اتصال أو الوصول إلى الموقع. تبقى المحفوظات والإعدادات والنشاط وبيانات التشخيص على جهازك حتى تختار تصديرها.\n\nلا ترسل الملاحظات إلا رسالتك وفئتها وأي تفاصيل عن التطبيق أو الجهاز تراجعها وتختار تضمينها. وتمر عبر Cloudflare إلى قضايا GitHub العامة. يُرجى عدم تضمين معلومات شخصية. وقد يعالج مقدّمو الخدمة البيانات الوصفية للطلب.\n\nيتصل البث والتنزيلات بمضيف الصوت، الذي قد يحتفظ بسجلات الطلبات. ولا توجد تحليلات خارجية ولا تقارير أعطال.\n\nخلفية الشفق اختيارية ومتوقفة افتراضيًا. وتصبح ثابتة عند إيقاف التشغيل مؤقتًا، أو إخفاء المشغّل، أو انتقال التطبيق إلى الخلفية، أو تفعيل توفير البطارية. ويكون لإعداد تقليل الحركة في هاتفك الأولوية دائمًا.\n\nعند وجود مشكلة في تسجيل أو في التشغيل، استخدم «تشخيص الصوت» أدناه. واذكر السورة وما حدث عند الإبلاغ عن مشكلة، ولا تصدّر بيانات التشخيص إلا إذا قصدت مشاركتها.',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('تراخيص الخطوط والبرمجيات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'المراجعة',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('حول التطبيق'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => AboutScreen(
                          developer: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DeveloperScreen(
                                handler: widget.handler,
                                store: widget.supportStore,
                                openRecording: widget.openRecording,
                              ),
                            ),
                          ),
                          credits: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CreditsScreen(),
                            ),
                          ),
                          feedback: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  FeedbackScreen(store: widget.supportStore),
                            ),
                          ),
                          licenses: () => showLicensePage(
                            context: context,
                            applicationName: 'المراجعة',
                          ),
                          privacy: () => _information(
                            'الخصوصية والمساعدة',
                            'تُحفظ محفوظاتك وإعداداتك ونشاط استماعك وتنزيلاتك على هذا الجهاز. ويأتي بث الصوت وتنزيلاته من Cloudinary، الذي قد يعالج البيانات الوصفية للطلب.\n\nإرسال الملاحظات اختياري، ويمر عبر Cloudflare إلى قضايا GitHub العامة. وتكون رسالتك وتفاصيل التطبيق أو الجهاز التي تختار تضمينها عامة. وقد يعالج مقدّمو الخدمة البيانات الوصفية للطلب. لا تضمّن معلومات شخصية.\n\nلا توجد حسابات ولا إعلانات ولا تحليلات خارجية ولا تقارير أعطال. وتبقى بيانات التشخيص على الجهاز حتى تختار تصديرها ومشاركتها.',
                          ),
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.bug_report_outlined),
                    title: const Text('تشخيص الصوت'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/diagnostics'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}
