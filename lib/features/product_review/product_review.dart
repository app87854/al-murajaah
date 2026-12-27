import 'package:flutter/material.dart';

import '../../core/theme/arabic_name.dart';
import '../catalog/catalog.dart';

enum ReviewPage { home, surahs, player }

/// Isolated design review. This fixture is never a playback request/checkpoint.
/// No handler, repository, network request or persistence is owned by a screen.
class ProductReview extends StatefulWidget {
  const ProductReview({
    super.key,
    required this.catalog,
    this.initialPage = ReviewPage.home,
  });
  final Catalog catalog;
  final ReviewPage initialPage;
  @override
  State<ProductReview> createState() => _ProductReviewState();
}

class _ProductReviewState extends State<ProductReview> {
  late ReviewPage page = widget.initialPage;
  late int tab = widget.initialPage == ReviewPage.surahs ? 1 : 0;
  String query = '';
  late CatalogRecording recording = widget.catalog.chapter(9);

  void previewAction() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('معاينة للتصميم. لم يتغير التشغيل ولا البيانات المحفوظة.'),
    ),
  );

  void openPlayer() => setState(() {
    recording = widget.catalog.chapter(9);
    page = ReviewPage.player;
  });

  @override
  Widget build(BuildContext context) {
    final isPlayer = page == ReviewPage.player;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        leading: isPlayer
            ? IconButton(
                tooltip: 'إغلاق المشغّل',
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                onPressed: () => setState(
                  () => page = tab == 0 ? ReviewPage.home : ReviewPage.surahs,
                ),
              )
            : null,
        title: Text(
          isPlayer
              ? 'الاستماع الآن'
              : page == ReviewPage.home
              ? 'المراجعة'
              : 'السور',
        ),
        actions: [
          IconButton(
            tooltip: isPlayer ? 'خيارات المشغّل' : 'الإعدادات',
            onPressed: previewAction,
            icon: Icon(isPlayer ? Icons.more_horiz : Icons.tune_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // This banner belongs to the review harness, not the proposed product.
          const _PreviewNotice(),
          Expanded(
            child: switch (page) {
              ReviewPage.home => _Home(
                onContinue: openPlayer,
                onBrowse: () => setState(() {
                  tab = 1;
                  page = ReviewPage.surahs;
                }),
                onFuture: previewAction,
              ),
              ReviewPage.surahs => _Surahs(
                catalog: widget.catalog,
                query: query,
                onQuery: (value) => setState(() => query = value),
                onSelect: (value) => setState(() {
                  recording = value;
                  page = ReviewPage.player;
                }),
              ),
              ReviewPage.player => _Player(
                recording: recording,
                onAction: previewAction,
              ),
            },
          ),
        ],
      ),
      bottomNavigationBar: isPlayer
          ? null
          : SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MiniPlayer(onOpen: openPlayer, onPlay: previewAction),
                  NavigationBar(
                    selectedIndex: tab,
                    onDestinationSelected: (value) {
                      if (value > 1) return;
                      setState(() {
                        tab = value;
                        page = value == 0 ? ReviewPage.home : ReviewPage.surahs;
                      });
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
                        label: 'المحفوظة',
                        enabled: false,
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.bar_chart_rounded),
                        label: 'النشاط',
                        enabled: false,
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

class _PreviewNotice extends StatelessWidget {
  const _PreviewNotice();
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Text(
      'معاينة تصميم · جلسة متوقفة توضيحية',
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSecondaryContainer),
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({
    required this.onContinue,
    required this.onBrowse,
    required this.onFuture,
  });
  final VoidCallback onContinue, onBrowse, onFuture;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'مراجعة قليلة،\nكل يوم.',
          style: text.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'ارجع إلى مقطعك بالوتيرة التي تناسبك.',
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Eyebrow('متابعة الاستماع'),
                const SizedBox(height: 12),
                const Align(
                  alignment: Alignment.centerRight,
                  child: ArabicName('التوبة'),
                ),
                Text(
                  'التوبة',
                  style: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'زارامي · حفص',
                  style: text.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                const _Pill('مقطع · 12:25–15:38'),
                const SizedBox(height: 12),
                Text('مراجعة اليوم', style: text.titleMedium),
                const SizedBox(height: 8),
                const LinearProgressIndicator(
                  value: 49 / 193,
                  minHeight: 4,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                const SizedBox(height: 8),
                Text(
                  'توقف عند 0:49 من 3:13 · المرة 2 من 5',
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onContinue,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('متابعة المقطع'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'مكتبة الاستماع',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 8,
            ),
            leading: Icon(Icons.menu_book_rounded, color: colors.primary),
            title: const Text('تصفح جميع السور'),
            subtitle: const Text('114 سورة · زارامي'),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: onBrowse,
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onFuture,
          icon: const Icon(Icons.favorite_border_rounded),
          label: const Text('المفضلة'),
        ),
        const SizedBox(height: 24),
        Text(
          'الاستماع اليومي',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          'سيظهر نشاطك هنا بعد الاستماع.',
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Surahs extends StatelessWidget {
  const _Surahs({
    required this.catalog,
    required this.query,
    required this.onQuery,
    required this.onSelect,
  });
  final Catalog catalog;
  final String query;
  final ValueChanged<String> onQuery;
  final ValueChanged<CatalogRecording> onSelect;
  @override
  Widget build(BuildContext context) {
    final rows = catalog.search(query);
    final colors = Theme.of(context).colorScheme;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  onChanged: onQuery,
                  decoration: const InputDecoration(
                    labelText: 'البحث في السور',
                    hintText: 'الاسم أو الرقم',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'زارامي · حفص · عدد السور: ${rows.length}',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        if (rows.isEmpty)
          const SliverFillRemaining(
            child: Center(
              child: Text('لا توجد سور مطابقة. جرّب اسمًا أو رقمًا.'),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            sliver: SliverList.separated(
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) =>
                  _SurahRow(recording: rows[index], onSelect: onSelect),
            ),
          ),
      ],
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.recording, required this.onSelect});
  final CatalogRecording recording;
  final ValueChanged<CatalogRecording> onSelect;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: recording.available ? () => onSelect(recording) : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${recording.number}',
                  style: text.titleSmall?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: ArabicName(recording.arabicName),
                    ),
                    Text(
                      'سورة ${recording.arabicName}',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      recording.available
                          ? '${playbackTime(recording.durationMs!)} · غير منزّلة'
                          : 'التسجيل قيد المراجعة',
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                recording.available
                    ? Icons.chevron_right_rounded
                    : Icons.info_outline_rounded,
                color: colors.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Player extends StatelessWidget {
  const _Player({required this.recording, required this.onAction});
  final CatalogRecording recording;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final passage = recording.number == 9;
    final duration = passage ? 193000 : recording.durationMs!;
    final position = passage ? 49000 : 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 30),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [colors.primaryContainer, colors.surface],
            ),
          ),
          child: Column(
            children: [
              Icon(Icons.graphic_eq_rounded, size: 40, color: colors.primary),
              const SizedBox(height: 10),
              ArabicName(recording.arabicName),
              const SizedBox(height: 8),
              Text(
                recording.arabicName,
                textAlign: TextAlign.center,
                style: text.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'زارامي · حفص',
                style: text.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Center(child: _Pill(passage ? 'مقطع · 12:25–15:38' : 'سورة كاملة')),
        const SizedBox(height: 12),
        if (passage)
          Text(
            'مراجعة اليوم',
            textAlign: TextAlign.center,
            style: text.titleMedium,
          ),
        const SizedBox(height: 16),
        Text(
          'متوقف مؤقتًا',
          textAlign: TextAlign.center,
          style: text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
        ),
        Slider(
          value: position.toDouble(),
          max: duration.toDouble(),
          onChanged: (_) => onAction(),
          semanticFormatterCallback: (value) =>
              '${playbackTime(value.round())} من ${passage ? 'المقطع' : 'السورة'}',
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(playbackTime(position), style: text.bodyMedium),
            Text(
              '−${playbackTime(duration - position)}',
              style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (passage)
          Text(
            'الموضع في المصدر 13:14 · طول المقطع 3 دقائق',
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 24,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'الرجوع 10 ثوانٍ',
              iconSize: 32,
              onPressed: onAction,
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
                onPressed: onAction,
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 42,
                  semanticLabel: 'استئناف التشغيل',
                ),
              ),
            ),
            IconButton(
              tooltip: 'التقديم 10 ثوانٍ',
              iconSize: 32,
              onPressed: onAction,
              icon: const Icon(Icons.forward_10_rounded),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Eyebrow('عدد مرات التشغيل'),
                    const SizedBox(height: 4),
                    Text(
                      passage ? 'المرة 2 من 5' : 'تشغيل مرة واحدة',
                      style: text.titleMedium,
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.repeat_rounded, size: 20),
                  label: const Text('تغيير'),
                ),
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
            TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.content_cut_rounded),
              label: const Text('إنشاء مقطع'),
            ),
            TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.download_rounded),
              label: const Text('تنزيل'),
            ),
            TextButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.favorite_border_rounded),
              label: const Text('إضافة إلى المفضلة'),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.onOpen, required this.onPlay});
  final VoidCallback onOpen, onPlay;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    child: InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
        child: Row(
          children: [
            Icon(
              Icons.graphic_eq_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'التوبة · مراجعة اليوم',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'متوقف مؤقتًا · المرة 2 من 5',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'استئناف المقطع',
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow_rounded),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Text(
    label,
    style: Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.primary,
      letterSpacing: 0,
      fontWeight: FontWeight.w700,
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onPrimaryContainer),
    ),
  );
}
