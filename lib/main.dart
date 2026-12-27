import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/audio/prototype_handler.dart';
import 'core/audio/android_diagnostics.dart';
import 'core/audio/prototype_store.dart';
import 'core/audio/sample_catalog.dart';
import 'core/audio/session_spec.dart';
import 'core/audio/transport_seek_bar.dart';
import 'core/theme/appearance_screen.dart';
import 'core/theme/themed_app.dart';
import 'core/theme/brand.dart';
import 'app/foundation_app.dart';
import 'app/product_dependencies.dart';
import 'features/support/support_content.dart';

Future<PrototypeHandler> createHandler(
  PrototypeStore store, {
  ProductDependencies? product,
}) async {
  final handler = await AudioService.init<PrototypeHandler>(
    builder: () => PrototypeHandler(
      store,
      listeningRecorder: product?.listening,
      knownDuration: product == null
          ? null
          : (id) =>
                product.catalog.recordings
                    .where((r) => r.assetId == id)
                    .firstOrNull
                    ?.durationMs ??
                storyRecordings
                    .where((r) => r.assetId == id)
                    .firstOrNull
                    ?.durationMs,
      assetResolver: product == null
          ? null
          : (id) =>
                product.assets[id] ??
                (throw StateError('التسجيل غير متاح: $id')),
      localResolver: product?.downloads.verifiedFile,
      verifiedDownloads: product?.downloads.verifiedDownloads,
      nextSession: product == null
          ? null
          : (current) {
              final number = product.catalog.recordings
                  .where((r) => r.assetId == current.assetId)
                  .map((r) => r.number)
                  .firstOrNull;
              if (number == null || number >= 114) return null;
              final next = product.catalog.recordings
                  .where((r) => r.number == number + 1)
                  .firstOrNull;
              if (next == null || !next.available || next.durationMs == null) {
                throw StateError(
                  'السورة التالية غير متاحة. افتح «السور» لاختيار تسجيل.',
                );
              }
              return SessionSpec(
                assetId: next.assetId,
                durationMs: next.durationMs!,
                speed: current.speed,
              );
            },
      streamAllowed: product == null
          ? null
          : (asset) => !product.retiredAssets.contains(asset.id),
    ),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'dev.almurajaah.diagnostic.audio',
      androidNotificationChannelName: 'تشغيل المقاطع',
      androidStopForegroundOnPause: false,
      rewindInterval: Duration(seconds: 10),
      fastForwardInterval: Duration(seconds: 10),
    ),
  );
  AudioService.asyncError.listen((error) {
    handler.recordDiagnostic('media-service-error: $error');
    debugPrint('MEDIA_SERVICE_ERROR $error');
  });
  await handler.initialize();
  return handler;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DiagnosticBootstrap());
}

/// Draw a focusable Flutter window before storage, native media initialization
/// or retained-file verification. A pending/failed restore stays visible.
class DiagnosticBootstrap extends StatefulWidget {
  const DiagnosticBootstrap({super.key, this.loader, this.firstFrameReady});
  final Future<PrototypeHandler> Function(void Function(String))? loader;
  final Future<void> Function()? firstFrameReady;
  @override
  State<DiagnosticBootstrap> createState() => _DiagnosticBootstrapState();
}

class _DiagnosticBootstrapState extends State<DiagnosticBootstrap> {
  PrototypeHandler? handler;
  FoundationDependencies? foundation;
  Object? error;
  bool nativeStarted = false;
  String status = 'جارٍ فتح مكتبة الاستماع…';
  final clock = Stopwatch()..start();
  Timer? _entranceTimer;
  bool _entranceFinished = false;
  static const entranceDuration = Duration(milliseconds: 2500);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_begin());
    });
  }

  Future<void> _begin() async {
    final firstFrameReady = widget.firstFrameReady;
    if (firstFrameReady != null) {
      await firstFrameReady();
    } else if (widget.loader == null) {
      // Paint the entrance and name before local preparation competes for the
      // platform and SQLite startup threads. Preparation and dwell then overlap.
      await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    }
    if (!mounted) return;
    unawaited(_present());
    unawaited(_initialize());
  }

  Future<void> _present() async {
    void finish() {
      if (!mounted || _entranceFinished) return;
      debugPrint(
        'ENTRANCE_END elapsedMs=${clock.elapsedMilliseconds} localReady=${handler != null}',
      );
      setState(() => _entranceFinished = true);
    }

    // The optional native timestamp must never gate the presentation timer.
    _entranceTimer = Timer(entranceDuration, finish);
    var nativeElapsed = 0;
    try {
      nativeElapsed =
          await const MethodChannel('dev.almurajaah/support')
              .invokeMethod<int>('entranceElapsedMs')
              .timeout(const Duration(milliseconds: 250)) ??
          0;
    } on MissingPluginException {
      // Other platforms count from the first rendered Flutter entrance.
    } on PlatformException {
      // Local presentation remains bounded if the optional timestamp fails.
    } on TimeoutException {
      // Keep the first-frame deadline if Android's platform thread is delayed.
    }
    if (!mounted || _entranceFinished) return;
    if (nativeElapsed <= 0) {
      debugPrint(
        'ENTRANCE firstFlutterMs=${clock.elapsedMilliseconds} nativeElapsedMs=unavailable fallbackMs=2500',
      );
      return;
    }
    final elapsed = nativeElapsed;
    final remaining = (entranceDuration.inMilliseconds - elapsed).clamp(
      0,
      entranceDuration.inMilliseconds,
    );
    debugPrint(
      'ENTRANCE firstFlutterMs=${clock.elapsedMilliseconds} nativeElapsedMs=$nativeElapsed remainingMs=$remaining',
    );
    _entranceTimer?.cancel();
    if (remaining == 0) {
      finish();
    } else {
      _entranceTimer = Timer(Duration(milliseconds: remaining), finish);
    }
  }

  @override
  void dispose() {
    _entranceTimer?.cancel();
    super.dispose();
  }

  void _status(String value) {
    if (mounted) setState(() => status = value);
  }

  Future<void> _initialize() async {
    final firstFrameMs = clock.elapsedMilliseconds;
    debugPrint('STARTUP_FIRST_FRAME elapsedMs=$firstFrameMs');
    try {
      final load = widget.loader;
      late PrototypeHandler result;
      if (load != null) {
        result = await load(_status);
      } else {
        _status('جارٍ فتح التفضيلات المحفوظة…');
        foundation = await FoundationDependencies.open();
        _status('جارٍ فتح بيانات الصوت المحفوظة…');
        final store = await PrototypeStore.open();
        _status('جارٍ فتح مكتبة السور…');
        foundation!.product = await ProductDependencies.open(
          foundation!.database,
          store,
        );
        nativeStarted = true;
        result = await createHandler(store, product: foundation!.product);
      }
      result.recordDiagnostic(
        'startup-ui-firstFrameMs=$firstFrameMs readyMs=${clock.elapsedMilliseconds}',
      );
      if (mounted) setState(() => handler = result);
    } catch (failure) {
      debugPrint(
        'STARTUP_ERROR elapsedMs=${clock.elapsedMilliseconds} $failure',
      );
      if (mounted) setState(() => error = failure);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (handler != null && _entranceFinished) {
      if (foundation != null) {
        return FoundationApp(handler: handler!, dependencies: foundation!);
      }
      return DiagnosticApp(handler: handler!);
    }
    return ThemedApp(
      appearance: foundation?.appearance,
      home: BrandedStartup(
        loading: _entranceFinished && error == null,
        failed: error != null,
        retry: nativeStarted
            ? null
            : () async {
                await foundation?.close();
                foundation = null;
                if (!mounted) return;
                setState(() => error = null);
                await _initialize();
              },
      ),
    );
  }
}

class DiagnosticApp extends StatelessWidget {
  const DiagnosticApp({super.key, required this.handler});
  final PrototypeHandler handler;
  @override
  Widget build(BuildContext context) =>
      ThemedApp(home: DiagnosticScreen(handler: handler));
}

class DiagnosticScreen extends StatefulWidget {
  const DiagnosticScreen({super.key, required this.handler, this.onAppearance});
  final PrototypeHandler handler;
  final VoidCallback? onAppearance;
  @override
  State<DiagnosticScreen> createState() => _DiagnosticScreenState();
}

class _DiagnosticScreenState extends State<DiagnosticScreen> {
  PrototypeHandler get h => widget.handler;
  String _diagnosticName(String id) =>
      samples
          .where((asset) => asset.id == id)
          .map((asset) => asset.name)
          .firstOrNull ??
      id;
  SampleAsset selected = samples.first;
  final a = TextEditingController(text: '2');
  final b = TextEditingController(text: '5');
  final title = TextEditingController(text: 'مقطع تشخيصي');
  int? count = 1;
  bool busy = false;
  bool downloading = false;
  bool exporting = false;
  String message = 'حمّل تسجيلًا لتحديد المدة.';
  List<SavedPassage> saved = [];
  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  Future<void> _refreshSaved() async {
    try {
      final result = await h.store.passages();
      if (mounted) setState(() => saved = result);
    } catch (error) {
      if (mounted) {
        setState(() => message = 'تعذّرت قراءة المقاطع المحفوظة: $error');
      }
    }
  }

  Future<void> download() async {
    final asset = selected;
    setState(() => downloading = true);
    var stage = 'downloading';
    final clock = Stopwatch()..start();
    h.recordDiagnostic('download-start ${asset.id}');
    try {
      await h.store.download(asset, (received, total) {
        if (mounted) {
          setState(() {
            message = stage == 'verifying'
                ? 'جارٍ التحقق من ${asset.name} ببصمة SHA-256… تظل عناصر التحكم في التشغيل متاحة.'
                : 'جارٍ تنزيل ${asset.name} ${(received * 100 / total).toStringAsFixed(0)}%';
          });
        }
      }, onStage: (value) => stage = value);
      h.recordDiagnostic(
        'download-verified ${asset.id} elapsedMs=${clock.elapsedMilliseconds}',
      );
      if (mounted) {
        setState(
          () => message =
              'تم التحقق من حجم البايتات وبصمة SHA-256. حمّل مجددًا لاستخدام الصوت المحلي.',
        );
      }
    } catch (error) {
      h.recordDiagnostic('download-failed ${asset.id}: $error');
      if (mounted) setState(() => message = 'فشل التنزيل: $error');
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<void> exportFile() async {
    setState(() => exporting = true);
    try {
      final platform = await AndroidDiagnostics.platformEvidence();
      final file = await h.exportDiagnosticFile(platform);
      final saved = await AndroidDiagnostics.saveFile(file);
      if (mounted) {
        setState(
          () => message = saved == null
              ? 'أُلغي التصدير؛ واحتُفظ بالنسخة الداخلية الكاملة.'
              : 'حُفظ ملف التشخيص الكامل: ${file.bytes} بايت؛ بصمة SHA-256: ${file.sha256}',
        );
      }
    } catch (error) {
      if (mounted) setState(() => message = 'فشل تصدير ملف التشخيص: $error');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  Future<void> action(Future<void> Function() operation) async {
    // Playback commands end editing. Clear the scope's focus history before
    // disabling buttons, so completion cannot restore focus to A/B and reopen
    // the keyboard after a previously dismissed editing session.
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => message = error.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  SessionSpec draft() {
    final duration = h.durations[selected.id];
    if (duration == null) throw StateError('حمّل هذا التسجيل أولًا.');
    return SessionSpec(
      assetId: selected.id,
      durationMs: duration,
      startMs: (double.parse(a.text) * 1000).round(),
      endMs: (double.parse(b.text) * 1000).round(),
      playCount: count,
      isPassage: true,
    );
  }

  @override
  void dispose() {
    a.dispose();
    b.dispose();
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('المراجعة'),
      actions: [
        IconButton(
          tooltip: 'المظهر',
          icon: const Icon(Icons.palette_outlined),
          onPressed: () {
            FocusScope.of(context).unfocus();
            if (widget.onAppearance != null) {
              widget.onAppearance!();
            } else {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppearanceScreen(),
                ),
              );
            }
          },
        ),
      ],
    ),
    body: ValueListenableBuilder<int>(
      valueListenable: h.revision,
      builder: (context, _, child) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'تشخيص الصوت. اجتاز اختبار الحلقة المحدودة الفعلي؛ وما يزال تعزيز الصوت على نطاق أوسع قيد الانتظار.',
          ),
          DropdownButton<SampleAsset>(
            value: selected,
            isExpanded: true,
            items: samples
                .map(
                  (asset) =>
                      DropdownMenuItem(value: asset, child: Text(asset.name)),
                )
                .toList(),
            onChanged: busy
                ? null
                : (asset) => setState(() {
                    selected = asset!;
                    message = 'حمّل هذا التسجيل.';
                  }),
          ),
          FilledButton(
            onPressed: busy
                ? null
                : () => action(() async {
                    final duration = await h.inspect(selected);
                    if (mounted) {
                      setState(
                        () => message =
                            'المدة ${(duration / 1000).toStringAsFixed(3)} ثانية؛ ${h.usingLocal ? 'ملف محلي موثّق' : 'بث'}',
                      );
                    }
                  }),
            child: const Text('تحميل التسجيل'),
          ),
          DropdownButton<bool>(
            value: h.forceStreaming,
            isExpanded: true,
            items: const [
              DropdownMenuItem(
                value: false,
                child: Text('تفضيل الملف المحلي الموثّق'),
              ),
              DropdownMenuItem(
                value: true,
                child: Text('فرض البث من الرابط الدقيق'),
              ),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() {
                    h.forceStreaming = value!;
                    message = 'يُطبَّق اختيار المصدر عند التحميل أو البدء. وتُحفظ الملفات المحتفظ بها.';
                  }),
          ),
          Text(message),
          if (h.lastError != null)
            Text(h.lastError!, style: const TextStyle(color: Colors.red)),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: a,
                  decoration: const InputDecoration(
                    labelText: 'أ: ثواني المصدر',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: b,
                  decoration: const InputDecoration(
                    labelText: 'ب: ثواني المصدر',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
            ],
          ),
          DropdownButton<int>(
            value: count,
            isExpanded: true,
            items: [1, 3, 10, null]
                .map(
                  (n) => DropdownMenuItem<int>(
                    value: n,
                    child: Text(n == null ? 'بلا توقف' : 'مجموع مرات التكرار: $n'),
                  ),
                )
                .toList(),
            onChanged: busy ? null : (n) => setState(() => count = n),
          ),
          FilledButton(
            onPressed: busy ? null : () => action(() => h.start(draft())),
            child: const Text('بدء المقطع / إعادة البدء من المرة الأولى'),
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => action(() async {
                    final duration =
                        h.durations[selected.id] ?? await h.inspect(selected);
                    await h.start(
                      SessionSpec(assetId: selected.id, durationMs: duration),
                    );
                  }),
            child: const Text('تشغيل السورة كاملة مرة واحدة'),
          ),
          Text(
            h.spec == null
                ? 'لا توجد جلسة'
                : '${h.diagnostics['assetName'] ?? _diagnosticName(h.spec!.assetId)} • ${h.spec!.isPassage ? 'حلقة المقطع' : 'السورة كاملة'} • المرة ${h.pass} من ${h.spec!.playCount ?? 'بلا توقف'} • ${h.usingLocal ? 'محلي' : 'بث'}',
          ),
          StreamBuilder<Duration>(
            stream: h.positionStream,
            initialData: h.position,
            builder: (context, position) {
              // Read the current event with the current queue index. A retained
              // StreamBuilder value can briefly belong to the previous item.
              final relative = h.position.inMilliseconds;
              final length = h.spec?.lengthMs ?? 1;
              return TransportSeekBar(
                spec: h.spec,
                positionMs: relative,
                enabled: !busy && h.spec != null,
                onSeek: (value) =>
                    action(() => h.seek(Duration(milliseconds: value))),
                semanticFormatter: (value) =>
                    'بعد ${(value / 1000).toStringAsFixed(1)} ثانية من بداية النطاق',
                positionLabels: (relative) => Text(
                  'النطاق ${(relative / 1000).toStringAsFixed(1)} ث / ${(length / 1000).toStringAsFixed(1)} ث؛ المصدر ${((h.spec?.relativeToSource(relative) ?? 0) / 1000).toStringAsFixed(1)} ث',
                ),
              );
            },
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: busy
                    ? null
                    : () => action(() => h.playing ? h.pause() : h.play()),
                child: Text(
                  h.completed
                      ? 'إعادة التشغيل'
                      : h.playing
                      ? 'إيقاف مؤقت'
                      : 'تشغيل',
                ),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => action(h.stop),
                child: const Text('إيقاف'),
              ),
            ],
          ),
          TextField(
            controller: title,
            decoration: const InputDecoration(labelText: 'اسم المقطع المحفوظ'),
          ),
          OutlinedButton(
            onPressed: busy
                ? null
                : () => action(() async {
                    await h.store.savePassage(title.text, draft());
                    await _refreshSaved();
                  }),
            child: const Text('حفظ المقطع'),
          ),
          for (final passage in saved)
            ListTile(
              title: Text(passage.title),
              subtitle: Text(_diagnosticName(passage.spec.assetId)),
              onTap: busy
                  ? null
                  : () => action(() async {
                      await h.inspect(assetById(passage.spec.assetId));
                      await h.start(passage.spec);
                    }),
            ),
          OutlinedButton(
            onPressed: busy || downloading ? null : download,
            child: const Text('تنزيل التسجيل الكامل والتحقق منه'),
          ),
          const Text(
            'تجربة التنزيل القديمة في المقدمة؛ أبقِ هذه الشاشة مفتوحة. استخدم المشغّل للمقاطع المحفوظة والفواصل ومؤقّت النوم.',
          ),
          const Divider(),
          Text(
            'المحرك: ${h.diagnostics['processingState']} • السرعة ${h.diagnostics['speed']} • حدة الصوت ${h.diagnostics['pitch']}',
          ),
          const Text(
            'يصف التقدّم ورقم المرة الخط الزمني للمشغّل؛ ويحتاج الصوت المسموع إلى تحقق بالاستماع.',
          ),
          OutlinedButton(
            onPressed: () {
              h.recordDiagnostic('HUMAN_AUDIBLE_PROBLEM');
              setState(
                () => message =
                    'سُجّل وقت مشكلة الاستماع؛ ويستمر التشغيل.',
              );
            },
            child: const Text('تحديد مشكلة مسموعة (مع استمرار التشغيل)'),
          ),
          OutlinedButton(
            onPressed: () async {
              final payload = h.diagnosticExport;
              final bytes = utf8.encode(payload);
              await Clipboard.setData(ClipboardData(text: payload));
              final copied = await Clipboard.getData('text/plain');
              final roundTripMatches = copied?.text == payload;
              h.recordDiagnostic(
                'clipboard-export bytes=${bytes.length} readbackMatches=$roundTripMatches',
              );
              if (mounted) {
                setState(
                  () => message =
                      'نُسخت اللقطة الأخيرة: ${bytes.length} بايت؛ بصمة SHA-256: ${sha256.convert(bytes)}؛ وقراءة الحافظة ${roundTripMatches ? 'مطابقة' : 'غير مطابقة'}. استخدم تصدير الملف الكامل للسجلات المحفوظة.',
                );
              }
            },
            child: const Text('نسخ تشخيصات الصوت'),
          ),
          OutlinedButton(
            onPressed: exporting ? null : exportFile,
            child: Text(
              exporting
                  ? 'جارٍ تجهيز ملف التشخيص…'
                  : 'تصدير ملف التشخيص الكامل',
            ),
          ),
          const Text('أحداث المحرك الأخيرة'),
          for (final line in h.events.value.reversed.take(12))
            Text(line, style: const TextStyle(fontSize: 11)),
        ],
      ),
    ),
  );
}
