import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/lanraragi_client.dart';
import '../models/archive.dart';
import '../utils/app_strings.dart';
import 'cover_card.dart';
import 'theme.dart';

class ArchiveTagGroup {
  const ArchiveTagGroup({required this.namespace, required this.tags});

  final String namespace;
  final List<String> tags;
}

class ArchiveDetailsDrawer extends StatelessWidget {
  const ArchiveDetailsDrawer({
    super.key,
    required this.archive,
    required this.categories,
    required this.availableStaticCategories,
    required this.isLoadingCategories,
    required this.isUpdatingCategories,
    required this.isUpdatingRating,
    required this.isDeletingArchive,
    required this.currentRating,
    required this.categoryMessage,
    required this.categoryMessageIsError,
    required this.groupedTags,
    required this.onClose,
    required this.onRead,
    required this.onDelete,
    required this.onRatingSelected,
    required this.onTagSelected,
    required this.onAddToCategory,
    required this.onRemoveFromCategory,
  });

  static const Color _background = Color(0xFF1A1A1A);
  static const Color _panel = Color(0xFF202020);
  static const Color _chip = Color(0xFF2A2A2A);
  static const Color _accent = Color(0xFF49D7E8);

  final Archive? archive;
  final List<LanraragiCategory> categories;
  final List<LanraragiCategory> availableStaticCategories;
  final bool isLoadingCategories;
  final bool isUpdatingCategories;
  final bool isUpdatingRating;
  final bool isDeletingArchive;
  final int? currentRating;
  final String? categoryMessage;
  final bool categoryMessageIsError;
  final List<ArchiveTagGroup> groupedTags;
  final VoidCallback onClose;
  final VoidCallback onRead;
  final VoidCallback onDelete;
  final ValueChanged<int> onRatingSelected;
  final ValueChanged<String> onTagSelected;
  final ValueChanged<String> onAddToCategory;
  final ValueChanged<String> onRemoveFromCategory;

  String _tagLabel(String namespace, String rawTag) {
    final separatorIndex = rawTag.indexOf(':');
    final value = separatorIndex == -1
        ? rawTag.trim()
        : rawTag.substring(separatorIndex + 1).trim();
    final formattedDate = _tryFormatTagDate(namespace, value);
    if (formattedDate != null) {
      return formattedDate;
    }
    return value;
  }

  String? _tryFormatTagDate(String namespace, String value) {
    final normalizedNamespace = namespace.toLowerCase();
    if (!normalizedNamespace.contains('date') &&
        !normalizedNamespace.contains('time')) {
      return null;
    }

    final epochValue = int.tryParse(value);
    if (epochValue == null) {
      return null;
    }

    final timestamp = epochValue < 1000000000000
        ? epochValue * 1000
        : epochValue;
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$month/$day/${date.year}';
  }

  Future<void> _openSourceUrl(String sourceUrl) async {
    final uri = Uri.tryParse(sourceUrl);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _buildSectionLabel(BuildContext context, String label) {
    return Text(
      label.replaceAll('_', ' ').toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: const Color(0xFF666666),
        fontSize: 10,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.18,
        fontFamily: 'Inter',
      ),
    );
  }

  List<LanraragiCategory> get _addableStaticCategories {
    final existingIds = categories.map((category) => category.id).toSet();
    return availableStaticCategories
        .where((category) => !existingIds.contains(category.id))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Inter'),
        iconButtonTheme: IconButtonThemeData(
          style:
              IconButton.styleFrom(
                foregroundColor: AppTheme.textSecondary,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
              ).copyWith(
                mouseCursor: const WidgetStatePropertyAll(
                  SystemMouseCursors.click,
                ),
              ),
        ),
      ),
      child: Material(
        color: _background,
        elevation: 0,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: AppTheme.border, width: 0.5),
            ),
          ),
          child: SafeArea(
            left: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 8),
                  child: Row(
                    children: [
                      const Spacer(),
                      IconButton(
                        onPressed: onClose,
                        icon: const Icon(Icons.close),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: archive == null
                      ? const SizedBox.shrink()
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 2 / 3,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.zero,
                                  child: ArchiveThumbnail(
                                    archive: archive!,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              SelectableText(
                                archive!.title,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: AppTheme.textPrimary,
                                      fontFamily: 'Inter',
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                archive!.pageCount == null
                                    ? 'Unknown page count'
                                    : '${archive!.pageCount} pages',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: AppTheme.textSecondary,
                                      fontFamily: 'Inter',
                                    ),
                              ),
                              const SizedBox(height: 10),
                              _ArchiveRatingRow(
                                currentRating: currentRating,
                                isUpdating: isUpdatingRating,
                                onSelected: onRatingSelected,
                              ),
                              const SizedBox(height: 16),
                              _buildSectionLabel(
                                context,
                                AppStrings.categoriesTitle,
                              ),
                              const SizedBox(height: 6),
                              if (isLoadingCategories)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: _accent,
                                  ),
                                )
                              else ...[
                                if (categories.isEmpty)
                                  Text(
                                    'Not in any categories.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: AppTheme.textSecondary,
                                          fontFamily: 'Inter',
                                        ),
                                  )
                                else
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: categories
                                        .map(
                                          (category) => InputChip(
                                            label: Text(category.name),
                                            onDeleted: isUpdatingCategories
                                                ? null
                                                : () => onRemoveFromCategory(
                                                    category.id,
                                                  ),
                                            mouseCursor:
                                                SystemMouseCursors.click,
                                            deleteIconColor:
                                                AppTheme.textSecondary,
                                            backgroundColor: _chip,
                                            labelStyle: const TextStyle(
                                              fontSize: 11,
                                              color: AppTheme.textPrimary,
                                              fontWeight: FontWeight.w500,
                                              fontFamily: 'Inter',
                                            ),
                                            side: BorderSide.none,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius: BorderRadius.zero,
                                            ),
                                          ),
                                        )
                                        .toList(growable: false),
                                  ),
                                const SizedBox(height: 8),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: _panel,
                                    border: Border.all(
                                      color: AppTheme.border,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      return _DrawerMenuButton<String>(
                                        width: constraints.maxWidth,
                                        label: _addableStaticCategories.isEmpty
                                            ? AppStrings.noStaticCategories
                                            : AppStrings.addToCategory,
                                        items: _addableStaticCategories
                                            .map(
                                              (category) =>
                                                  _DrawerMenuOption<String>(
                                                    value: category.id,
                                                    label: category.name,
                                                  ),
                                            )
                                            .toList(growable: false),
                                        onSelected:
                                            isUpdatingCategories ||
                                                _addableStaticCategories.isEmpty
                                            ? (_) {}
                                            : (categoryId) {
                                                if (categoryId != null) {
                                                  onAddToCategory(categoryId);
                                                }
                                              },
                                      );
                                    },
                                  ),
                                ),
                                if (categoryMessage != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    categoryMessage!,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: categoryMessageIsError
                                              ? AppTheme.crimson
                                              : AppTheme.textSecondary,
                                          fontFamily: 'Inter',
                                        ),
                                  ),
                                ],
                              ],
                              if (archive!.sourceUrl != null &&
                                  archive!.sourceUrl!.trim().isNotEmpty) ...[
                                const SizedBox(height: 16),
                                _buildSectionLabel(context, 'Source'),
                                const SizedBox(height: 6),
                                MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: () => _openSourceUrl(
                                      archive!.sourceUrl!.trim(),
                                    ),
                                    behavior: HitTestBehavior.opaque,
                                    child: Text(
                                      archive!.sourceUrl!.trim(),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: _accent,
                                            decoration:
                                                TextDecoration.underline,
                                            decorationColor: _accent,
                                            fontFamily: 'Inter',
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              for (final namespace in groupedTags) ...[
                                _buildSectionLabel(
                                  context,
                                  namespace.namespace,
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: namespace.tags
                                      .map(
                                        (tag) => ActionChip(
                                          onPressed: () => onTagSelected(tag),
                                          mouseCursor: SystemMouseCursors.click,
                                          label: Text(
                                            _tagLabel(namespace.namespace, tag),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: _accent,
                                              fontWeight: FontWeight.w500,
                                              fontFamily: 'Inter',
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 0,
                                          ),
                                          visualDensity: const VisualDensity(
                                            horizontal: -2,
                                            vertical: -3,
                                          ),
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          backgroundColor: _chip,
                                          side: BorderSide.none,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: BorderRadius.zero,
                                          ),
                                        ),
                                      )
                                      .toList(growable: false),
                                ),
                                const SizedBox(height: 12),
                              ],
                              if (groupedTags.isEmpty)
                                Text(
                                  'No tags available.',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: AppTheme.textSecondary,
                                        fontFamily: 'Inter',
                                      ),
                                ),
                            ],
                          ),
                        ),
                ),
                if (archive != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: isDeletingArchive ? null : onDelete,
                            style:
                                OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFDA7D86),
                                  side: const BorderSide(
                                    color: Color(0xFF6A343A),
                                    width: 0.5,
                                  ),
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.zero,
                                  ),
                                ).copyWith(
                                  mouseCursor: const WidgetStatePropertyAll(
                                    SystemMouseCursors.click,
                                  ),
                                ),
                            child: Text(
                              isDeletingArchive ? 'Deleting...' : 'Delete',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isDeletingArchive ? null : onRead,
                            style:
                                ElevatedButton.styleFrom(
                                  backgroundColor: _accent,
                                  foregroundColor: const Color(0xFF03161A),
                                  elevation: 0,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.zero,
                                  ),
                                ).copyWith(
                                  mouseCursor: const WidgetStatePropertyAll(
                                    SystemMouseCursors.click,
                                  ),
                                ),
                            child: const Text('Read'),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArchiveRatingRow extends StatelessWidget {
  const _ArchiveRatingRow({
    required this.currentRating,
    required this.isUpdating,
    required this.onSelected,
  });

  final int? currentRating;
  final bool isUpdating;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(5, (index) {
        final starValue = index + 1;
        final isActive = currentRating != null && starValue <= currentRating!;
        return IconButton(
          onPressed: isUpdating ? null : () => onSelected(starValue),
          tooltip: '$starValue star${starValue == 1 ? '' : 's'}',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          mouseCursor: isUpdating
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          icon: Icon(
            Icons.star,
            size: 18,
            color: isActive ? ArchiveDetailsDrawer._accent : AppTheme.textMuted,
          ),
        );
      }),
    );
  }
}

class _DrawerMenuOption<T> {
  const _DrawerMenuOption({required this.value, required this.label});

  final T value;
  final String label;
}

class _DrawerMenuButton<T> extends StatelessWidget {
  const _DrawerMenuButton({
    required this.width,
    required this.label,
    required this.items,
    required this.onSelected,
  });

  final double width;
  final String label;
  final List<_DrawerMenuOption<T>> items;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MenuAnchor(
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(
          ArchiveDetailsDrawer._background,
        ),
        surfaceTintColor: WidgetStatePropertyAll(Colors.transparent),
        elevation: WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        ),
      ),
      menuChildren: items
          .map(
            (item) => MenuItemButton(
              onPressed: () => onSelected(item.value),
              style: MenuItemButton.styleFrom(
                foregroundColor: AppTheme.textPrimary,
                backgroundColor: ArchiveDetailsDrawer._background,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.zero,
                ),
                textStyle: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w500,
                ),
              ),
              child: SizedBox(
                width: width - 32,
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          )
          .toList(growable: false),
      builder: (context, controller, child) {
        return MouseRegion(
          cursor: items.isEmpty
              ? SystemMouseCursors.basic
              : SystemMouseCursors.click,
          child: GestureDetector(
            onTap: items.isEmpty
                ? null
                : () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: width,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: items.isEmpty
                              ? AppTheme.textMuted
                              : AppTheme.textPrimary,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.expand_more,
                      size: 16,
                      color: items.isEmpty
                          ? AppTheme.textMuted
                          : ArchiveDetailsDrawer._accent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
