import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../../app/product_dependencies.dart';
import '../../core/audio/prototype_handler.dart';
import '../../core/audio/session_spec.dart';
import '../../core/audio/recording_source.dart';
import '../../core/audio/transport_seek_bar.dart';
import '../../core/theme/arabic_name.dart';
import '../../core/theme/product_components.dart';
import '../../core/theme/brand.dart';
import '../../core/theme/home_reading.dart';
import '../catalog/catalog.dart';
import '../activity/activity_screen.dart';
import '../settings/product_settings.dart';
import 'aurora_backdrop.dart';
import 'product_controller.dart';
import 'passage_editor.dart';
import 'saved_sheet.dart';
import 'playback_options.dart';
import 'passage_library.dart';
import 'duration_display.dart';
import 'main_tab_pager.dart';

class ProductShell extends StatefulWidget {
  const ProductShell({
    super.key,
    required this.handler,
    required this.dependencies,
  });
  final PrototypeHandler handler;
  final ProductDependencies dependencies;
  @override
  State<ProductShell> createState() => _ProductShellState();
}

class _ProductShellState extends State<ProductShell> {
  late final controller = ProductController(
    widget.handler,
    widget.dependencies,
  );
  int tab = 0;
  bool player = false, onlyDownloaded = false, onlyFavorites = false;
  bool starredScreen = false, editing = false;
  StreamSubscription<bool>? notificationClicks;
  String query = '';
  final search = TextEditingController();
  final homeScroll = ScrollController();
  @override
  void initState() {
    super.initState();
    controller.addListener(_refresh);
    unawaited(controller.initialize());
    notificationClicks = AudioService.notificationClicked.listen((clicked) {
      if (clicked && mounted && !editing) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        starredScreen = false;
        _openCurrent();
      }
    });
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    homeScroll.dispose();
    controller.removeListener(_refresh);
    notificationClicks?.cancel();
    controller.dispose();
    search.dispose();
    super.dispose();
  }

  void _open(RecordingSource recording) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => player = true);
    unawaited(controller.select(recording));
  }

  void _openCurrent() {
    FocusManager.instance.primaryFocus?.unfocus();
    controller.showActive();
    setState(() => player = true);
  }

  bool get _originActive =>
      widget.handler.displaySession?.assetId.startsWith('brother-') == true ||
      widget.handler.displaySession?.assetId.startsWith('origin-') == true;

  void _openSaved(
    LibraryPassage passage, {
    bool playNow = false,
    bool edit = false,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    controller.viewSaved(passage);
    setState(() => player = true);
    if (playNow) unawaited(controller.playViewed(restart: true));
    if (edit) unawaited(_passage(edit: true));
  }

  void _allSurahs() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      tab = 1;
      starredScreen = false;
      player = false;
      onlyFavorites = false;
      onlyDownloaded = false;
      query = '';
      search.clear();
    });
  }

  void _filteredSurahs({bool downloaded = false, bool favorites = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      tab = 1;
      starredScreen = false;
      player = false;
      onlyDownloaded = downloaded;
      onlyFavorites = favorites;
      query = '';
      search.clear();
    });
  }

  void _playRow(RecordingSource recording) {
    _open(recording);
    unawaited(controller.playViewed(restart: true));
  }

  Future<void> _download(RecordingSource recording) async {
    try {
      await widget.dependencies.downloads.enqueue(recording.audioAsset);
    } catch (error) {
      if (mounted) _notice('تعذّر بدء التنزيل. حاول مرة أخرى.');
    }
  }

  void _notice(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
  Future<void> _delete(RecordingSource recording) async {
    final local = controller.localSourceInUse(recording);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف تنزيل ${recording.displayName}؟'),
        content: Text(
          local
              ? 'سيتوقف التشغيل. وستبقى مقاطعك المحفوظة ومعلومات التسجيل.'
              : 'ستبقى مقاطعك المحفوظة ومعلومات التسجيل. ويمكنك تنزيله مرة أخرى.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(local ? 'إيقاف وحذف' : 'حذف التنزيل'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final bytes = await controller.deleteAudio(recording, stopLocal: local);
      if (mounted) _notice('حُرّرت ${(bytes / 1000000).toStringAsFixed(1)} ميغابايت');
    } catch (error) {
      if (mounted) _notice('تعذّر حذف التنزيل. حاول مرة أخرى.');
    }
  }

  Future<void> _passage({bool edit = false}) async {
    final view = controller.displayedSpec;
    if (view == null) return;
    final spec = editorSourceSpec(view, controller.selected?.durationMs);
    FocusManager.instance.primaryFocus?.unfocus();
    final existing = controller.saved
        .where((p) => p.id == controller.savedId)
        .firstOrNull;
    PlaybackPreview? preview;
    editing = true;
    bool ownsOriginal() => widget.handler.spec?.sameItem(view) == true;
    bool ownsPreview() =>
        preview?.ownsPlayback == true &&
        widget.handler.spec?.assetId == spec.assetId;
    int listeningPosition() {
      final current = widget.handler.spec;
      return current != null && (ownsOriginal() || ownsPreview())
          ? current
                .relativeToSource(widget.handler.position.inMilliseconds)
                .clamp(0, spec.durationMs)
          : spec.startMs;
    }

    Future<void> audition(int target, {required bool play}) async {
      final start = target.clamp(0, spec.durationMs - 1000);
      await (preview ??= widget.handler.beginPreview()).preview(
        SessionSpec(
          assetId: spec.assetId,
          durationMs: spec.durationMs,
          startMs: start,
          endMs: spec.durationMs,
          isPassage: true,
          speed: spec.speed,
          passageTitle: 'معاينة تحديد المقطع',
        ),
        autoPlay: play,
      );
      if (target > start && ownsPreview()) {
        await preview!.seek(Duration(milliseconds: target - start));
      }
    }

    Future<void> seekInSurah(int target) async {
      final current = widget.handler.spec;
      final ours = ownsOriginal() || ownsPreview();
      if (current != null &&
          ours &&
          target >= current.startMs &&
          target <= current.endMs) {
        if (ownsPreview()) {
          await preview!.seek(Duration(milliseconds: target - current.startMs));
        } else {
          await controller.seek(target - current.startMs);
        }
      } else {
        await audition(target, play: ours && widget.handler.playing);
      }
    }

    Future<void> toggleSelection() async {
      if (ownsPreview()) {
        await preview!.setPlaying(!widget.handler.playing);
      } else if (ownsOriginal()) {
        await controller.toggle();
      } else {
        await audition(listeningPosition(), play: true);
      }
    }

    final draft = await Navigator.of(context).push<PassageDraft>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([widget.handler.revision, controller]),
          builder: (_, _) => StreamBuilder<Duration>(
            stream: widget.handler.positionStream,
            builder: (_, _) => PassageEditor(
              spec: spec,
              sourcePositionMs: listeningPosition(),
              recordingName: controller.selected?.displayName ?? 'تسجيل محفوظ',
              playing:
                  (ownsOriginal() || ownsPreview()) && widget.handler.playing,
              previewing: ownsPreview(),
              playbackStatus: ownsOriginal()
                  ? controller.status
                  : 'استمع أو انتقل في التسجيل لاختيار مقطعك',
              onSeek: seekInSurah,
              onToggle: toggleSelection,
              title: edit ? (existing?.title ?? controller.draftTitle) : '',
              note: edit ? (existing?.row.note ?? controller.draftNote) : '',
              editing: edit,
              active: ownsOriginal(),
              onPreview: (clip) async {
                // A preview is temporary and never saves or edits the main draft.
                await (preview ??= widget.handler.beginPreview()).preview(clip);
              },
            ),
          ),
        ),
      ),
    );
    editing = false;
    if (draft != null && mounted) {
      try {
        if (!draft.play) await preview?.restore();
        await controller.saveDraft(
          draft.spec,
          draft.title,
          note: draft.note,
          create: !edit,
        );
        if (draft.play) {
          preview?.commit();
          await controller.playViewed(restart: true);
        }
        if (mounted) {
          _notice('حُفظ المقطع');
        }
      } catch (error) {
        await preview?.restore();
        if (mounted) {
          _notice(
            error is SavedPlaybackUpdateException
                ? 'حُفظ المقطع، لكن تعذّر تحديث المشغّل أو المكتبة. أعد فتحه للتحقق من النطاق الجديد.'
                : 'تعذّر حفظ المقطع. وبقي مقطعك المحفوظ دون تغيير. حاول مرة أخرى.',
          );
        }
      }
    } else {
      await preview?.restore();
      controller.editPassage(view);
    }
  }

  Future<void> _count(int result) async {
    final spec = controller.displayedSpec;
    if (spec == null) return;
    if (mounted) {
      if (result == -2) {
        final input = TextEditingController(text: '${spec.playCount ?? 3}');
        String? error;
        final custom = await showDialog<int>(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
              title: const Text('عدد تكرار مخصص'),
              scrollable: true,
              content: Semantics(
                label: 'مجموع مرات التشغيل، بما فيها المرة الأولى',
                child: TextField(
                  controller: input,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'مرات التكرار (1–999)',
                    prefixIcon: const Icon(Icons.loop_rounded),
                    errorText: error,
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إلغاء'),
                ),
                FilledButton(
                  onPressed: () {
                    final n = int.tryParse(input.text);
                    if (n == null || n < 1 || n > 999) {
                      refresh(() => error = 'أدخل عددًا من 1 إلى 999');
                      return;
                    }
                    FocusScope.of(ctx).unfocus();
                    Navigator.pop(ctx, n);
                  },
                  child: const Text('تطبيق'),
                ),
              ],
            ),
          ),
        );
        if (custom != null) await controller.changeCount(custom);
      } else {
        await controller.changeCount(result == 0 ? null : result);
      }
    }
  }

  Future<void> _options() async {
    final view = controller.displayedSpec;
    if (view == null) return;
    final result = await showModalBottomSheet<SessionSpec>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PlaybackOptions(
        spec: view,
        active: controller.viewedIsActive,
        canSleep: controller.viewedIsActive,
        sleepLabel: widget.handler.sleepLabel,
        finishCurrentPass: widget.handler.sleepFinishesPass,
        onSleep: (minutes, finish) => controller.viewedIsActive
            ? widget.handler.setSleepTimer(
                minutes <= 0 ? null : Duration(minutes: minutes),
                afterPass: minutes == -1,
                finishCurrentPass: finish,
              )
            : Future.value(),
      ),
    );
    if (result != null && mounted) {
      try {
        await controller.applyOptions(speed: result.speed, gapMs: result.gapMs);
      } catch (_) {
        if (mounted) _notice('تعذّر تطبيق خيارات التشغيل. حاول مرة أخرى.');
      }
    }
  }

  void _saved({bool starred = false}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      player = false;
      starredScreen = starred;
      tab = starred ? 0 : 2;
    });
  }

  void _settings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (settingsContext) => ProductSettings(
          db: widget.dependencies.downloads.db,
          homeText: widget.dependencies.homeText,
          listening: widget.dependencies.listening,
          catalogWarning: widget.dependencies.catalogWarning,
          handler: widget.handler,
          supportStore: widget.dependencies.supportStore,
          openRecording: (recording, playNow) {
            Navigator.of(settingsContext).popUntil((route) => route.isFirst);
            if (playNow) {
              _playRow(recording);
            } else {
              _open(recording);
            }
          },
          onImported: () async {
            await widget.dependencies.homeText.restore();
            await controller.refreshSaved();
          },
          downloaded: () {
            Navigator.of(settingsContext).pop();
            _filteredSurahs(downloaded: true);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.handler.displaySession;
    return PopScope(
      canPop:
          !player &&
          !starredScreen &&
          tab == 0 &&
          MediaQuery.viewInsetsOf(context).bottom == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          if (MediaQuery.viewInsetsOf(context).bottom > 0) {
            FocusManager.instance.primaryFocus?.unfocus();
            return;
          }
          setState(() {
            if (player) {
              player = false;
            } else {
              starredScreen = false;
              tab = 0;
            }
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: MediaQuery.textScalerOf(context).scale(16) > 22
              ? 96
              : 64,
          leading: player || starredScreen
              ? IconButton(
                  tooltip: player ? 'إغلاق المشغّل' : 'العودة إلى الرئيسية',
                  icon: Icon(
                    player
                        ? Icons.keyboard_arrow_down_rounded
                        : Icons.arrow_back,
                  ),
                  onPressed: () => setState(() {
                    if (player) {
                      player = false;
                    } else {
                      starredScreen = false;
                    }
                  }),
                )
              : null,
          title:
              !player &&
                  !starredScreen &&
                  tab == 0 &&
                  MediaQuery.textScalerOf(context).scale(16) <= 22
              ? const BrandWordmark()
              : Text(
                  player
                      ? 'المشغّل'
                      : starredScreen
                      ? 'المميّزة بنجمة'
                      : tab == 2
                      ? 'المكتبة'
                      : tab == 0
                      ? (MediaQuery.textScalerOf(context).scale(16) > 22
                            ? 'الرئيسية'
                            : 'المراجعة')
                      : tab == 3
                      ? 'النشاط'
                      : 'السور',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
          actions: [
            if (!player && !starredScreen && tab == 0)
              ListeningStreakBadge(
                db: widget.dependencies.downloads.db,
                open: () => setState(() => tab = 3),
              ),
            IconButton(
              tooltip: 'الإعدادات',
              onPressed: _settings,
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
        ),
        body: Column(
          children: [
            if (controller.message != null)
              MaterialBanner(
                leading: Icon(
                  Icons.error_outline_rounded,
                  color: Theme.of(context).colorScheme.secondary,
                ),
                content: Text(controller.message!),
                actions: [
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context)
                          .snackBarTheme
                          .actionTextColor,
                    ),
                    onPressed: () {
                      controller.message = null;
                      _refresh();
                    },
                    child: const Text('إغلاق'),
                  ),
                ],
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Offstage(
                    offstage: player || starredScreen,
                    child: TickerMode(
                      enabled: !player && !starredScreen,
                      child: MainTabPager(
                        index: tab,
                        onChanged: (value) {
                          FocusManager.instance.primaryFocus?.unfocus();
                          setState(() => tab = value);
                        },
                        pages: [
                          _home(context),
                          _surahs(context),
                          SavedSheet(
                            controller: controller,
                            open: (passage, playNow, edit) => _openSaved(
                              passage,
                              playNow: playNow,
                              edit: edit,
                            ),
                          ),
                          ActivityScreen(
                            db: widget.dependencies.downloads.db,
                            saveError: widget.dependencies.listening?.error,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (player)
                    Stack(
                      fit: StackFit.expand,
                      children: [
                        ListenableBuilder(
                          listenable: widget.handler.revision,
                          builder: (_, _) => StreamBuilder<Duration>(
                            stream: widget.handler.positionStream,
                            builder: (_, _) =>
                                _player(context, controller.selected, spec),
                          ),
                        ),
                      ],
                    ),
                  if (starredScreen && !player)
                    SavedSheet(
                      key: const ValueKey('combined-starred'),
                      controller: controller,
                      combinedStarred: starredScreen,
                      openSurah: (recording, playNow) =>
                          playNow ? _playRow(recording) : _open(recording),
                      open: (passage, playNow, edit) =>
                          _openSaved(passage, playNow: playNow, edit: edit),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: player
            ? null
            : SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (spec != null)
                      ListenableBuilder(
                        listenable: widget.handler.revision,
                        builder: (_, _) => _miniPlayer(context),
                      ),
                    NavigationBar(
                      selectedIndex: tab,
                      onDestinationSelected: (value) {
                        FocusManager.instance.primaryFocus?.unfocus();
                        if (value == 2) {
                          _saved();
                          return;
                        }
                        setState(() {
                          tab = value;
                          starredScreen = false;
                        });
                        if (value == 1) _allSurahs();
                      },
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home_rounded),
                          label: 'الرئيسية',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.menu_book_outlined),
                          selectedIcon: Icon(Icons.menu_book_rounded),
                          label: 'السور',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.bookmark_border_rounded),
                          label: 'المكتبة',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.bar_chart_rounded),
                          label: 'النشاط',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _home(BuildContext context) {
    final recent = List<LibraryPassage>.of(controller.saved)
      ..sort((a, b) => b.row.updatedUtcMs.compareTo(a.row.updatedUtcMs));
    return ListView(
      key: const PageStorageKey('product-home'),
      controller: homeScroll,
      padding: AppSpace.page,
      children: [
        HomeReading(
          active: tab == 0 && !player && !starredScreen,
          scroll: homeScroll,
          preferences: widget.dependencies.homeText,
        ),
        const SizedBox(height: 24),
        ListenableBuilder(
          listenable: widget.handler.revision,
          builder: (context, _) => _continueListening(context),
        ),
        const SizedBox(height: 16),
        TodayActivity(
          db: widget.dependencies.downloads.db,
          open: () => setState(() {
            tab = 3;
            starredScreen = false;
          }),
        ),
        const SizedBox(height: 24),
        Wrap(
          key: const ValueKey('home-library-shortcuts'),
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: _allSurahs,
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('كل السور'),
            ),
            TextButton.icon(
              onPressed: () => _saved(starred: true),
              icon: const Icon(Icons.star_border_rounded),
              label: const Text('المميّزة بنجمة'),
            ),
            TextButton.icon(
              onPressed: () => _filteredSurahs(downloaded: true),
              icon: const Icon(Icons.download_done_rounded),
              label: const Text('التنزيلات'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (controller.saved.isNotEmpty) ...[
          SectionHeading(
            'المقاطع الأخيرة',
            action: TextButton(
              onPressed: _saved,
              child: const Text('عرض الكل'),
            ),
          ),
          for (final passage in recent.take(3)) ...[
            CollectionTile(
              title: passage.title,
              starred: controller.passageFavorites.contains(passage.id),
              details:
                  '${passage.recordingName} · ${playbackTime(passage.spec.startMs)} – ${playbackTime(passage.spec.endMs)}',
              warning: passage.review
                  ? 'يلزم مراجعة التسجيل والطوابع الزمنية'
                  : null,
              onOpen: () => _openSaved(passage),
              actions: [
                IconButton(
                  tooltip: 'تشغيل ${passage.title}',
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: () => _openSaved(passage, playNow: true),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.gap),
          ],
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _continueListening(BuildContext context) {
    final theme = Theme.of(context), text = theme.textTheme;
    final light = theme.brightness == Brightness.light;
    final surface = light
        ? const Color(0xffeaf8f6)
        : theme.colorScheme.primaryContainer;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: light
          ? BorderSide(color: theme.colorScheme.primary.withValues(alpha: .18))
          : BorderSide.none,
    );
    final current = controller.activeRecording;
    if (widget.handler.displaySession == null) {
      return Card(
        color: surface,
        shape: shape,
        child: ListTile(
          leading: const Icon(Icons.headphones_rounded),
          title: const Text('ابدأ الاستماع'),
          subtitle: const Text('اختر سورة للبدء'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: _allSurahs,
        ),
      );
    }
    return Card(
      color: surface,
      shape: shape,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'استماعك',
                    style: text.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                if (current != null && current.arabicName.isNotEmpty)
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ArabicName(current.arabicName),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(_activeTitle, style: text.titleLarge)),
                const SizedBox(width: 8),
                PlaybackStateIndicator(
                  label: controller.status,
                  progressing: widget.handler.progressing,
                  loading: widget.handler.loading,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _originActive
                  ? '${widget.handler.displaySession!.isPassage ? '${controller.activeName} · ' : ''}${widget.dependencies.assets[widget.handler.displaySession?.assetId]?.reciter ?? ''}'
                  : widget.handler.displaySession!.isPassage
                  ? '${controller.activeName} · زارامي'
                  : 'زارامي · حفص',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const ValueKey('continue-listening'),
              onPressed: () {
                _openCurrent();
                if (!widget.handler.playRequested && !widget.handler.loading) {
                  unawaited(controller.playViewed());
                }
              },
              icon: Icon(
                widget.handler.playRequested
                    ? Icons.open_in_full_rounded
                    : Icons.play_arrow_rounded,
              ),
              label: const Text('متابعة الاستماع'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _surahs(BuildContext context) {
    final queue = widget.dependencies.downloads;
    final rows = widget.dependencies.catalog
        .search(query)
        .where(
          (r) =>
              (!onlyDownloaded || queue.entry(r.assetId).state == 'verified') &&
              (!onlyFavorites || controller.favorites.contains('${r.number}')),
        )
        .toList();
    return CustomScrollView(
      key: const PageStorageKey('product-surahs'),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSearchField(
                  controller: search,
                  label: 'البحث في السور',
                  onChanged: (value) => setState(() => query = value),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilterChip(
                      label: const Text('الكل'),
                      selected: !onlyDownloaded && !onlyFavorites,
                      onSelected: (_) => _allSurahs(),
                    ),
                    FilterChip(
                      label: const Text('المنزّلة'),
                      selected: onlyDownloaded,
                      onSelected: (value) =>
                          setState(() => onlyDownloaded = value),
                    ),
                    FilterChip(
                      label: const Text('المميّزة بنجمة'),
                      selected: onlyFavorites,
                      onSelected: (value) =>
                          setState(() => onlyFavorites = value),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'زارامي · حفص · ${rows.length} سورة',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        if (rows.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyCollection(
              icon: Icons.search_rounded,
              title: 'لا توجد سور مطابقة',
              message: 'جرّب اسمًا أو مرشّحًا آخر.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.separated(
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.gap),
              itemBuilder: (context, index) {
                final recording = rows[index],
                    download = queue.entry(rows[index].assetId);
                return Column(
                  children: [
                    CollectionTile(
                      title: 'سورة ${recording.arabicName}',
                      details: recording.available
                          ? '${playbackTime(recording.durationMs!)}${{'none', 'verified'}.contains(download.state) ? '' : ' · ${download.label}'}'
                          : 'التسجيل قيد المراجعة',
                      heading: Align(
                        alignment: Alignment.centerRight,
                        child: ArabicName(recording.arabicName),
                      ),
                      leading: SurahNumberBadge(recording.number),
                      starred: controller.favorites.contains(
                        '${recording.number}',
                      ),
                      onOpen: recording.available
                          ? () => _open(recording)
                          : null,
                      actions: [
                        if (recording.available)
                          IconButton(
                            tooltip: download.state == 'verified'
                                ? 'حذف تنزيل ${recording.displayName}'
                                : download.active
                                ? 'إلغاء تنزيل ${recording.displayName}'
                                : download.state == 'failed'
                                ? 'إعادة محاولة تنزيل ${recording.displayName}'
                                : 'تنزيل ${recording.displayName}',
                            icon: Icon(
                              download.state == 'verified'
                                  ? Icons.delete_outline_rounded
                                  : download.active
                                  ? Icons.close_rounded
                                  : download.state == 'failed'
                                  ? Icons.refresh_rounded
                                  : Icons.download_rounded,
                            ),
                            onPressed: download.state == 'verified'
                                ? () => _delete(recording)
                                : download.active
                                ? () => queue.cancel(recording.assetId)
                                : () => _download(recording),
                          ),
                        IconButton(
                          tooltip: 'تشغيل ${recording.displayName}',
                          onPressed: recording.available
                              ? () => _playRow(recording)
                              : null,
                          icon: const Icon(Icons.play_arrow_rounded),
                        ),
                      ],
                    ),
                    if (download.active)
                      LinearProgressIndicator(
                        value: download.state == 'verifying'
                            ? null
                            : download.received / recording.byteSize,
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _player(
    BuildContext context,
    RecordingSource? recording,
    SessionSpec? spec,
  ) {
    final text = Theme.of(context).textTheme,
        colors = Theme.of(context).colorScheme;
    spec = controller.displayedSpec;
    final isActive = controller.viewedIsActive;
    final savedPassage = controller.saved
        .where((p) => p.id == controller.savedId)
        .firstOrNull;
    final position = (isActive ? widget.handler.position.inMilliseconds : 0)
        .clamp(0, spec?.lengthMs ?? 0);
    final ready = spec != null;
    final passageTitle = isActive
        ? spec?.passageTitle ?? controller.draftTitle
        : savedPassage?.title ?? controller.draftTitle;
    final download = recording == null
        ? null
        : widget.dependencies.downloads.entry(recording.assetId);
    return SafeArea(
      top: false,
      child: ListView(
        key: const PageStorageKey('product-player'),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: Theme.of(context).brightness == Brightness.dark
                    ? [const Color(0xff005351), colors.surface]
                    : [const Color(0xff91ded8), colors.surface],
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: widget.handler.revision,
                    builder: (_, _) => AuroraBackdrop(
                      db: widget.dependencies.downloads.db,
                      playing: widget.handler.progressing,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.headphones_rounded,
                        size: 40,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 10),
                      if (recording != null && recording.arabicName.isNotEmpty)
                        ArabicName(recording.arabicName),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              spec?.isPassage == true && passageTitle.isNotEmpty
                                  ? passageTitle
                                  : recording?.displayName ?? 'تسجيل محفوظ',
                              textAlign: TextAlign.center,
                              style: text.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PlaybackStateIndicator(
                            label: controller.viewedBusy
                                ? 'جارٍ تحميل الصوت…'
                                : isActive
                                ? controller.status
                                : 'جاهز للتشغيل',
                            progressing: isActive && widget.handler.progressing,
                            loading:
                                controller.viewedBusy ||
                                (isActive && widget.handler.loading),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (spec?.isPassage == true && passageTitle.isNotEmpty)
                        Text(
                          recording?.displayName ?? 'تسجيل محفوظ',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium,
                        ),
                      Text(
                        recording?.credit ?? 'زارامي · حفص',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Center(
            child: Chip(
              label: Text(
                spec?.isPassage == true
                    ? 'مقطع · ${playbackTime(spec!.startMs)}–${playbackTime(spec.endMs)}'
                    : spec?.isOrigin == true
                    ? 'تلاوة'
                    : 'السورة كاملة',
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!isActive && widget.handler.displaySession != null)
            TextButton.icon(
              onPressed: _openCurrent,
              icon: PlaybackStateIndicator(
                label: controller.status,
                progressing: widget.handler.progressing,
                loading: widget.handler.loading,
              ),
              label: Text(_activeTitle, textAlign: TextAlign.center),
            ),
          TransportSeekBar(
            spec: spec,
            positionMs: position,
            enabled:
                ready &&
                isActive &&
                !controller.busy &&
                !widget.handler.loading,
            onSeek: controller.seek,
            semanticFormatter: (value) =>
                '${playbackTime(value.round())} من ${spec?.isPassage == true
                    ? 'المقطع'
                    : spec?.isOrigin == true
                    ? 'التسجيل'
                    : 'السورة'}',
            positionLabels: (preview) => Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text(playbackTime(preview))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        spec == null ? '–:––' : playbackTime(spec.lengthMs),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                if (spec?.isPassage == true)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'الموضع في المصدر (${spec!.sourceLabel}): ${playbackTime(spec.relativeToSource(preview))} · طول المقطع: ${passageLengthLabel(spec.lengthMs)}',
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 24,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'رجوع 10 ثوانٍ',
                iconSize: 32,
                onPressed:
                    ready &&
                        isActive &&
                        !controller.busy &&
                        !widget.handler.loading
                    ? () => unawaited(controller.seek(position - 10000))
                    : null,
                icon: const Icon(Icons.replay_10_rounded),
              ),
              SizedBox(
                width: 76,
                height: 76,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  onPressed: ready
                      ? () => unawaited(
                          controller.viewedBusy ||
                                  (isActive && widget.handler.playRequested)
                              ? controller.pause()
                              : controller.playViewed(),
                        )
                      : null,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        controller.viewedBusy ||
                                (isActive && widget.handler.playRequested)
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 42,
                        semanticLabel:
                            controller.viewedBusy ||
                                (isActive && widget.handler.playRequested)
                            ? 'إيقاف التشغيل مؤقتًا'
                            : isActive && widget.handler.completed
                            ? 'إعادة التشغيل'
                            : 'تشغيل التسجيل',
                      ),
                      if (controller.viewedBusy ||
                          (isActive && widget.handler.loading))
                        SizedBox(
                          width: 62,
                          height: 62,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'تقديم 10 ثوانٍ',
                iconSize: 32,
                onPressed: ready && isActive && !controller.busy
                    ? () => unawaited(controller.seek(position + 10000))
                    : null,
                icon: const Icon(Icons.forward_10_rounded),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                ),
                onPressed: ready ? _passage : null,
                icon: const Icon(Icons.content_cut_rounded),
                label: const Text('تحديد مقطع'),
              ),
              if (savedPassage != null)
                TextButton.icon(
                  onPressed: ready ? () => _passage(edit: true) : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('تحرير المقطع'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppChoiceField<int>(
                    label: 'مرات التكرار',
                    leading: RepeatCountIcon(spec?.playCount),
                    selectedText: spec?.playCount == null ? 'متواصل' : '',
                    semanticLabel: spec?.playCount == null
                        ? 'مرات تشغيل متواصلة'
                        : '${spec!.playCount} مرة تشغيل في المجموع${spec.continuesToNext ? '. تليها السورة التالية.' : ''}',
                    value: spec?.playCount ?? 0,
                    options: {
                      for (final count in {
                        1,
                        3,
                        5,
                        10,
                        33,
                        if (spec?.playCount != null) spec!.playCount!,
                      }.toList()..sort())
                        count: '$count',
                      0: 'متواصل',
                      -2: 'مخصص',
                    },
                    onChanged:
                        ready &&
                            !controller.viewedBusy &&
                            !(isActive && widget.handler.loading)
                        ? (count) {
                            if (count != null) unawaited(_count(count));
                          }
                        : null,
                  ),
                  const SizedBox(height: 8),
                  if (spec == null || spec.continuesToNext)
                    Text('➜', style: text.bodySmall),
                  if (isActive)
                    Text(controller.countLabel, style: text.labelLarge)
                  else if (spec?.playCount == null && spec != null)
                    Text('∞', style: text.labelLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isActive || controller.viewedBusy)
                TextButton.icon(
                  onPressed: () => unawaited(controller.stop()),
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('إيقاف'),
                ),
              if (isActive)
                TextButton.icon(
                  onPressed: ready && widget.handler.spec != null
                      ? _options
                      : null,
                  icon: const Icon(Icons.bedtime_outlined),
                  label: Text('مؤقّت النوم: ${widget.handler.sleepLabel}'),
                ),
              TextButton.icon(
                onPressed: ready ? _options : null,
                icon: const Icon(Icons.tune_rounded),
                label: Text('الخيارات · ${spec?.speed ?? 1}×'),
              ),
              if (spec?.isPassage == true)
                TextButton(
                  onPressed: () => unawaited(controller.playFullViewed()),
                  child: Text(
                    spec?.isOrigin == true
                        ? 'تشغيل التسجيل كاملًا'
                        : 'تشغيل السورة كاملة',
                  ),
                ),
              if (recording != null && spec?.isPassage != true)
                TextButton.icon(
                  onPressed: () => unawaited(controller.favorite(recording)),
                  icon: Icon(
                    (recording.isOrigin
                            ? controller.recordingFavorites.contains(
                                recording.assetId,
                              )
                            : controller.favorites.contains(
                                '${recording.number}',
                              ))
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                  ),
                  label: Text(
                    recording.isOrigin
                        ? controller.recordingFavorites.contains(
                                recording.assetId,
                              )
                              ? 'إزالة التمييز بنجمة عن التلاوة'
                              : 'تمييز التلاوة بنجمة'
                        : controller.favorites.contains('${recording.number}')
                        ? 'إزالة التمييز بنجمة عن السورة'
                        : 'تمييز السورة بنجمة',
                  ),
                ),
              if (savedPassage != null)
                TextButton.icon(
                  onPressed: () =>
                      unawaited(controller.favoritePassage(savedPassage)),
                  icon: Icon(
                    controller.passageFavorites.contains(controller.savedId)
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                  ),
                  label: Text(
                    controller.passageFavorites.contains(controller.savedId)
                        ? 'إزالة التمييز بنجمة عن المقطع'
                        : 'تمييز المقطع بنجمة',
                  ),
                ),
            ],
          ),
          if (recording != null && download != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(download.label, style: text.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      '${(recording.byteSize / 1000000).toStringAsFixed(1)} ميغابايت · تشغيل دون اتصال.',
                    ),
                    if (download.active)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: LinearProgressIndicator(
                          value: download.state == 'verifying'
                              ? null
                              : download.received / recording.byteSize,
                        ),
                      ),
                    const SizedBox(height: 10),
                    if (download.state == 'verified')
                      OutlinedButton.icon(
                        onPressed: () => _delete(recording),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('حذف التنزيل'),
                      )
                    else if (download.active)
                      OutlinedButton(
                        onPressed: () => widget.dependencies.downloads.cancel(
                          recording.assetId,
                        ),
                        child: const Text('إلغاء التنزيل'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: () => _download(recording),
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          download.state == 'failed'
                              ? 'إعادة محاولة التنزيل'
                              : 'تنزيل',
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String get _activeTitle {
    final title = widget.handler.displaySession?.passageTitle?.trim();
    return widget.handler.displaySession?.isPassage == true
        ? (title == null || title.isEmpty
              ? 'مقطع ${controller.activeName}'
              : title)
        : controller.activeName;
  }

  Widget _miniPlayer(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.primaryContainer,
    child: InkWell(
      key: const ValueKey('mini-player-open'),
      onTap: _openCurrent,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
        child: Row(
          children: [
            PlaybackStateIndicator(
              label: controller.status,
              progressing: widget.handler.progressing,
              loading: widget.handler.loading,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _activeTitle,
                    style: Theme.of(context).textTheme.labelLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _originActive
                        ? '${widget.handler.displaySession?.isPassage == true ? '${controller.activeName} · ' : ''}${widget.dependencies.assets[widget.handler.displaySession?.assetId]?.reciter ?? ''} · ${controller.status}'
                        : '${widget.handler.displaySession?.isPassage == true ? '${controller.activeName} · ' : ''}زارامي · ${controller.status}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: widget.handler.playRequested
                  ? 'إيقاف التشغيل مؤقتًا'
                  : 'استئناف التشغيل',
              onPressed: () => unawaited(controller.toggleActive()),
              icon: Icon(
                widget.handler.playRequested
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
