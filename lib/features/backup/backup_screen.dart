import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/arabic_count.dart';
import '../../core/theme/themed_app.dart';
import '../../core/theme/product_components.dart';
import '../activity/listening_recorder.dart';
import 'metadata_backup.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.backup,
    this.listening,
    this.onImported,
  });
  final MetadataBackup backup;
  final ListeningRecorder? listening;
  final Future<void> Function()? onImported;
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static const _documents = MethodChannel('dev.almurajaah/metadata');
  bool _busy = false, _applySettings = false;
  BackupPreview? _preview;
  String? _message;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } on FormatException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _message = 'النسخ الاحتياطي إلى ملف غير متاح على هذه المنصة بعد.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'تعذّر إتمام عملية النسخ الاحتياطي. بقيت بياناتك الحالية كما هي. حاول مرة أخرى.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
    await widget.listening?.flush();
    final text = await widget.backup.export();
    final base = await getApplicationSupportDirectory();
    final directory = Directory('${base.path}/metadata-backups');
    await directory.create(recursive: true);
    final file = File(
      '${directory.path}/al-murajaah-backup-${DateTime.now().toUtc().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(text, flush: true);
    try {
      final saved = await _documents.invokeMethod<bool>('saveBackup', {
        'path': file.path,
      });
      if (mounted) {
        setState(
          () => _message = saved == true
              ? 'حُفظت النسخة الاحتياطية للبيانات الوصفية وتم التحقق منها. ملفات الصوت غير مشمولة.'
              : 'أُلغي التصدير.',
        );
      }
    } finally {
      await file.delete();
    }
  });

  Future<void> _open() => _run(() async {
    if (mounted) setState(() => _preview = null);
    final text = await _documents.invokeMethod<String>('openBackup');
    if (text == null) return;
    final preview = await widget.backup.preview(text);
    if (mounted) {
      setState(() {
        _preview = preview;
        _applySettings = false;
      });
    }
  });

  Future<void> _import() => _run(() async {
    final preview = _preview;
    if (preview == null) return;
    final appearance = AppearanceScope.of(context);
    final result = await widget.backup.import(
      preview,
      applySettings: _applySettings,
    );
    var refreshMessage = '';
    if (_applySettings) {
      final theme = (preview.data['settings'] as BackupRow)['theme'] as String;
      if (!await appearance.select(ThemeMode.values.byName(theme))) {
        refreshMessage = ' أعد الفتح لتحديث المظهر.';
      }
    }
    try {
      await widget.onImported?.call();
    } catch (_) {
      refreshMessage += ' أعد الفتح لتحديث المكتبة المحفوظة.';
    }
    if (mounted) {
      setState(() {
        _preview = null;
        _message =
            'استُورد ${arabicCount(result.passages, one: 'مقطع', two: 'مقطعان', few: 'مقاطع', many: 'مقطعًا')} و${arabicCount(result.events, one: 'سجل استماع', two: 'سجلّا استماع', few: 'سجلات استماع', many: 'سجل استماع')}. وبقي ${arabicCount(result.conflicts, one: 'مقطع متعارض', two: 'مقطعان متعارضان', few: 'مقاطع متعارضة', many: 'مقطعًا متعارضًا')} دون تغيير. وبقي الصوت والتنزيلات الحالية كما هي.$refreshMessage';
      });
    }
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('النسخ الاحتياطي والاستعادة')),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: AppSpace.page,
        children: [
          Text(
            'حافظ على سلامة مكتبتك',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const Text(
            'انسخ المقاطع والمفضلة والإعدادات ووقت الاستماع المقاس احتياطيًا. ملفات الصوت غير مشمولة؛ نزّل التسجيلات على حدة على الجهاز الجديد.',
          ),
          const SizedBox(height: 12),
          const Text(
            'تحتوي النسخة الاحتياطية على أسماء المقاطع وملاحظاتها وعادات الاستماع. اختر مكان حفظها ولا تشاركها إلا كما تقصد.',
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy ? null : _export,
            icon: const Icon(Icons.save_alt_rounded),
            label: const Text('تصدير النسخة الاحتياطية للبيانات الوصفية'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _open,
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('اختيار نسخة احتياطية للاستيراد'),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: LinearProgressIndicator(),
            ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Semantics(liveRegion: true, child: Text(_message!)),
            ),
          if (_preview case final preview?) ...[
            const SizedBox(height: 24),
            Text(
              'مراجعة الاستيراد',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              '${arabicCount(preview.newPassages, one: 'مقطع جديد', two: 'مقطعان جديدان', few: 'مقاطع جديدة', many: 'مقطعًا جديدًا')} · ${arabicCount(preview.samePassages, one: 'نسخة مكررة', two: 'نسختان مكررتان', few: 'نسخ مكررة', many: 'نسخةً مكررةً')} دون تغيير',
            ),
            Text(
              '${arabicCount(preview.newEvents, one: 'سجل استماع جديد', two: 'سجلّا استماع جديدان', few: 'سجلات استماع جديدة', many: 'سجل استماع جديدًا')} · ${arabicCount(preview.duplicateEvents, one: 'نسخة مكررة', two: 'نسختان مكررتان', few: 'نسخ مكررة', many: 'نسخةً مكررةً')} تم تخطيها',
            ),
            Text(
              '${arabicCount(preview.conflicts.length, one: 'تعارض', two: 'تعارضان', few: 'تعارضات', many: 'تعارضًا')} في المقاطع: ستبقى نسخك الحالية كما هي.',
            ),
            for (final title in preview.conflicts.take(20))
              Text('إبقاء الحالي: $title'),
            const SizedBox(height: 12),
            const Text(
              'تُضاف عناصر المفضلة. وتبقى المحفوظات الحالية وأهداف الأيام والنشاط والتنزيلات والتشغيل كما هي. ولا يضيف استيراد النسخة نفسها مرة أخرى وقت الاستماع مرتين.',
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تطبيق الإعدادات من النسخة الاحتياطية'),
              subtitle: const Text(
                'إيقاف هذا الخيار يُبقي سمتك الحالية وإعداد الحركة والهدف وسياسة التنزيل كما هي.',
              ),
              value: _applySettings,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _applySettings = value),
            ),
            FilledButton(
              onPressed: _busy ? null : _import,
              child: const Text('استيراد البيانات الوصفية المراجعة'),
            ),
            TextButton(
              onPressed: _busy ? null : () => setState(() => _preview = null),
              child: const Text('إلغاء الاستيراد'),
            ),
          ],
        ],
      ),
    ),
  );
}
