import 'package:flutter/material.dart';

import '../../core/arabic_count.dart';
import '../../core/theme/product_components.dart';

import 'product_controller.dart';
import 'passage_library.dart';
import '../catalog/catalog.dart';
import '../support/support_content.dart';
import '../../core/audio/recording_source.dart';

class SavedSheet extends StatefulWidget {
  const SavedSheet({
    super.key,
    required this.controller,
    required this.open,
    this.combinedStarred = false,
    this.openSurah,
  });
  final ProductController controller;
  final void Function(LibraryPassage, bool play, bool edit) open;
  final void Function(RecordingSource, bool play)? openSurah;
  final bool combinedStarred;
  @override
  State<SavedSheet> createState() => _SavedSheetState();
}

class _SavedSheetState extends State<SavedSheet> {
  String query = '', sort = 'Recent';
  bool starred = false;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  Future<void> _menu(LibraryPassage p, String action) async {
    final c = widget.controller;
    try {
      if (action == 'Edit') {
        widget.open(p, false, true);
        return;
      }
      if (action == 'Star') {
        await c.favoritePassage(p);
        return;
      }
      if (action == 'Delete') {
        final yes = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('حذف ${p.title}؟'),
            content: const Text(
              'سيُحذف هذا المقطع المحفوظ فقط. وسيبقى الصوت وبقية المحفوظات.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('حذف'),
              ),
            ],
          ),
        );
        if (yes == true) {
          await c.library.delete(p.id);
          await c.refreshSaved();
        }
        return;
      }
      final name = TextEditingController(
        text: action == 'Duplicate' ? '${p.title} (نسخة)' : p.title,
      );
      final value = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(action == 'Rename' ? 'إعادة تسمية المقطع' : 'نسخ المقطع'),
          content: TextField(
            controller: name,
            decoration: const InputDecoration(labelText: 'اسم المقطع'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isNotEmpty) {
                  FocusScope.of(ctx).unfocus();
                  Navigator.pop(ctx, name.text.trim());
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      );
      // The route animation may still hold the field; dispose after completion.
      if (value != null) {
        if (action == 'Rename') {
          await c.renamePassage(p, value);
        } else {
          await c.library.save(
            value,
            p.spec,
            note: p.row.note,
            speed: p.row.speed,
          );
          await c.refreshSaved();
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر حفظ هذا التغيير. حاول مرة أخرى.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final surahs = widget.combinedStarred
        ? c.dependencies.catalog
              .search(query)
              .where((r) => c.favorites.contains('${r.number}'))
              .toList()
        : <CatalogRecording>[];
    final rows = c.saved
        .where(
          (p) =>
              (p.title.toLowerCase().contains(query.toLowerCase()) ||
                  p.recordingName.toLowerCase().contains(
                    query.toLowerCase(),
                  )) &&
              (!(starred || widget.combinedStarred) ||
                  c.passageFavorites.contains(p.id)),
        )
        .toList();
    final recitations = widget.combinedStarred
        ? storyRecordings
              .where(
                (r) =>
                    c.recordingFavorites.contains(r.assetId) &&
                    r.creditName.toLowerCase().contains(query.toLowerCase()),
              )
              .toList()
        : <StoryRecording>[];
    rows.sort(
      (a, b) => sort == 'Name'
          ? a.title.toLowerCase().compareTo(b.title.toLowerCase())
          : b.row.updatedUtcMs.compareTo(a.row.updatedUtcMs),
    );
    return CustomScrollView(
      key: PageStorageKey('saved-${widget.combinedStarred}'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppSearchField(
                  label: widget.combinedStarred
                      ? 'البحث في العناصر المميّزة بنجمة'
                      : 'البحث في المقاطع المحفوظة',
                  onChanged: (v) => setState(() => query = v),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!widget.combinedStarred)
                      FilterChip(
                        selectedColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        labelStyle: TextStyle(
                          color: !starred
                              ? Theme.of(context).colorScheme.onPrimaryContainer
                              : null,
                        ),
                        label: const Text('كل المقاطع'),
                        selected: !starred,
                        onSelected: (_) => setState(() => starred = false),
                      ),
                    if (!widget.combinedStarred)
                      FilterChip(
                        selectedColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        labelStyle: TextStyle(
                          color: starred
                              ? Theme.of(context).colorScheme.onPrimaryContainer
                              : null,
                        ),
                        label: const Text('المميّزة بنجمة'),
                        selected: starred,
                        onSelected: (_) => setState(() => starred = true),
                      ),
                    PopupMenuButton<String>(
                      tooltip: 'ترتيب المقاطع',
                      initialValue: sort,
                      itemBuilder: (_) => [
                        for (final s in ['Recent', 'Name'])
                          CheckedPopupMenuItem(
                            value: s,
                            checked: sort == s,
                            child: Text(s == 'Recent' ? 'الأحدث' : 'الاسم'),
                          ),
                      ],
                      onSelected: (v) => setState(() => sort = v),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.sort_rounded, size: 20),
                            const SizedBox(width: 8),
                            Text(sort == 'Recent' ? 'الأحدث' : 'الاسم'),
                            const Icon(Icons.expand_more_rounded, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.combinedStarred
                      ? '${surahs.length} سورة · ${arabicCount(rows.length, one: 'مقطع', two: 'مقطعان', few: 'مقاطع', many: 'مقطعًا')}${recitations.isEmpty ? '' : ' · ${recitations.length} تلاوة'}'
                      : arabicCount(
                          rows.length,
                          one: 'مقطع محفوظ',
                          two: 'مقطعان محفوظان',
                          few: 'مقاطع محفوظة',
                          many: 'مقطعًا محفوظًا',
                        ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        if (rows.isEmpty && surahs.isEmpty && recitations.isEmpty)
          SliverToBoxAdapter(
            child: EmptyCollection(
              icon: widget.combinedStarred || starred
                  ? Icons.star_border_rounded
                  : Icons.bookmark_border_rounded,
              title: query.isNotEmpty
                  ? 'لا توجد نتائج مطابقة'
                  : widget.combinedStarred || starred
                  ? 'لا توجد عناصر مميّزة بنجمة بعد'
                  : 'احفظ مقطعًا لتعود إليه',
              message: query.isNotEmpty
                  ? 'جرّب اسمًا آخر أو غيّر المرشّح.'
                  : widget.combinedStarred
                  ? 'ميّز سورة أو تلاوة أو مقطعًا محفوظًا بنجمة لتجده هنا.'
                  : starred
                  ? 'ميّز مقطعًا محفوظًا بنجمة لتجده هنا.'
                  : 'افتح سورة واختر «تحديد مقطع» لحفظ نطاق من أ إلى ب.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.separated(
              itemCount: surahs.length + recitations.length + rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpace.gap),
              itemBuilder: (context, index) {
                if (index < surahs.length) {
                  final r = surahs[index];
                  return CollectionTile(
                    title: 'سورة ${r.arabicName}',
                    leading: SurahNumberBadge(r.number),
                    details: 'سورة · السورة كاملة',
                    onOpen: () => widget.openSurah!(r, false),
                    actions: [
                      IconButton(
                        tooltip: 'تشغيل ${r.displayName}',
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: () => widget.openSurah!(r, true),
                      ),
                      IconButton(
                        tooltip: 'إزالة التمييز بنجمة عن ${r.displayName}',
                        icon: const Icon(Icons.star_rounded),
                        onPressed: () => c.favorite(r),
                      ),
                    ],
                  );
                }
                if (index < surahs.length + recitations.length) {
                  final r = recitations[index - surahs.length];
                  return CollectionTile(
                    title: r.name,
                    details: 'تلاوة · ${r.asset.reciter}',
                    onOpen: () => widget.openSurah!(r, false),
                    actions: [
                      IconButton(
                        tooltip: 'تشغيل ${r.displayName}',
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: () => widget.openSurah!(r, true),
                      ),
                      IconButton(
                        tooltip: 'إزالة التمييز بنجمة عن ${r.displayName}',
                        icon: const Icon(Icons.star_rounded),
                        onPressed: () => c.favorite(r),
                      ),
                    ],
                  );
                }
                final p = rows[index - surahs.length - recitations.length];
                return CollectionTile(
                  title: p.title,
                  active: c.handler.displaySession?.passageId == p.id,
                  starred: c.passageFavorites.contains(p.id),
                  details:
                      '${widget.combinedStarred ? 'مقطع · ' : ''}${p.recordingName}\n${playbackTime(p.row.startMs)} – ${playbackTime(p.row.endMs)}',
                  warning: p.review
                      ? 'استُبدل التسجيل — راجع الطوابع الزمنية'
                      : null,
                  onOpen: () => widget.open(p, false, false),
                  actions: [
                    IconButton(
                      tooltip: 'تشغيل ${p.title}',
                      onPressed: () => widget.open(p, true, false),
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'إدارة ${p.title}',
                      onSelected: (v) => _menu(p, v),
                      itemBuilder: (_) => [
                        for (final s in [
                          'Edit',
                          'Rename',
                          'Duplicate',
                          'Star',
                          'Delete',
                        ])
                          PopupMenuItem(
                            value: s,
                            child: Text(
                              s == 'Star' && c.passageFavorites.contains(p.id)
                                  ? 'إزالة التمييز بنجمة'
                                  : switch (s) {
                                      'Edit' => 'تحرير',
                                      'Rename' => 'إعادة تسمية',
                                      'Duplicate' => 'نسخ',
                                      'Star' => 'تمييز بنجمة',
                                      _ => 'حذف',
                                    },
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}
