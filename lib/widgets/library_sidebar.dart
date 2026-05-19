import 'package:flutter/material.dart';

import '../models/archive.dart';
import '../models/on_deck_entry.dart';
import '../utils/app_strings.dart';
import 'cover_card.dart';
import 'theme.dart';

class LibrarySidebar extends StatelessWidget {
  static const _appIconAsset = 'assets/icon/app_icon.png';
  static const _background = Color(0xFF1A1A1A);
  static const _panel = Color(0xFF202020);
  static const _accent = Color(0xFF49D7E8);
  static const _accentForeground = Color(0xFF03161A);

  const LibrarySidebar({
    super.key,
    required this.compact,
    required this.onDeckEntries,
    required this.onRandomPick,
    required this.onOpenSettings,
    required this.onOpenOnDeck,
    required this.isPickingRandom,
    required this.isLoadingOnDeck,
    required this.onDeckMessage,
    required this.onDeckMessageIsError,
    required this.randomPickMessage,
    required this.randomPickMessageIsError,
  });

  final bool compact;
  final List<OnDeckEntry> onDeckEntries;
  final VoidCallback onRandomPick;
  final VoidCallback onOpenSettings;
  final ValueChanged<OnDeckEntry> onOpenOnDeck;
  final bool isPickingRandom;
  final bool isLoadingOnDeck;
  final String? onDeckMessage;
  final bool onDeckMessageIsError;
  final String? randomPickMessage;
  final bool randomPickMessageIsError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Inter'),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: _background,
          border: Border(right: BorderSide(color: AppTheme.border, width: 0.5)),
        ),
        child: SafeArea(
          bottom: false,
          child: compact ? _buildCompact(context) : _buildExpanded(context),
        ),
      ),
    );
  }

  Widget _buildBrandIcon(double size) {
    return ClipRRect(
      borderRadius: BorderRadius.zero,
      child: Image.asset(
        _appIconAsset,
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _buildExpanded(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildBrandIcon(34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppStrings.appTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isPickingRandom ? null : onRandomPick,
              style:
                  ElevatedButton.styleFrom(
                    backgroundColor: _accent,
                    foregroundColor: _accentForeground,
                    disabledBackgroundColor: const Color(0xFF2C6670),
                    disabledForegroundColor: const Color(0xFFB4DDE3),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                    textStyle: theme.textTheme.labelLarge?.copyWith(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                    ),
                  ).copyWith(
                    mouseCursor: const WidgetStatePropertyAll(
                      SystemMouseCursors.click,
                    ),
                  ),
              icon: isPickingRandom
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _accentForeground,
                      ),
                    )
                  : const Icon(Icons.casino_outlined, size: 18),
              label: Text(
                isPickingRandom
                    ? AppStrings.pickingRandom
                    : AppStrings.randomPick,
              ),
            ),
          ),
          if (randomPickMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              randomPickMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: randomPickMessageIsError
                    ? AppTheme.crimson
                    : AppTheme.textMuted,
                fontFamily: 'Inter',
              ),
            ),
          ],
          const SizedBox(height: 22),
          Expanded(
            child: _Scrollbarless(
              child: ListView(
                children: [
                  Text(
                    AppStrings.onDeckTitle,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppTheme.textMuted,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (isLoadingOnDeck)
                    const Align(
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _accent,
                        ),
                      ),
                    )
                  else if (onDeckEntries.isEmpty)
                    Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        onDeckMessage ?? AppStrings.recentInProgressPlaceholder,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: onDeckMessageIsError
                              ? AppTheme.crimson
                              : AppTheme.textMuted,
                          fontFamily: 'Inter',
                        ),
                      ),
                    )
                  else
                    ...onDeckEntries.indexed.expand(
                      (entry) => [
                        if (entry.$1 > 0)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Divider(
                              height: 1,
                              thickness: 0.5,
                              color: AppTheme.border,
                            ),
                          ),
                        _OnDeckCoverTile(
                          entry: entry.$2,
                          onTap: () => onOpenOnDeck(entry.$2),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _SidebarActionTile(
            icon: Icons.settings,
            label: AppStrings.settingsTitle,
            onTap: onOpenSettings,
          ),
        ],
      ),
    );
  }

  Widget _buildCompact(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      child: Column(
        children: [
          _buildBrandIcon(36),
          const SizedBox(height: 14),
          Tooltip(
            message: isPickingRandom
                ? AppStrings.pickingRandomTooltip
                : AppStrings.randomPick,
            child: _SidebarIconButton(
              icon: isPickingRandom
                  ? Icons.hourglass_top
                  : Icons.casino_outlined,
              onTap: isPickingRandom ? null : onRandomPick,
              accent: _accent,
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: _Scrollbarless(
              child: ListView(
                children: [
                  if (isLoadingOnDeck)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Align(
                        alignment: Alignment.center,
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: _accent,
                          ),
                        ),
                      ),
                    ),
                  for (final entry in onDeckEntries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Tooltip(
                        message:
                            '${entry.title}\n${entry.currentPage} / ${entry.totalPages}',
                        child: _CompactOnDeckThumb(
                          entry: entry,
                          onTap: () => onOpenOnDeck(entry),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Tooltip(
            message: AppStrings.settingsTitle,
            child: _SidebarIconButton(
              icon: Icons.settings,
              onTap: onOpenSettings,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnDeckCoverTile extends StatelessWidget {
  const _OnDeckCoverTile({required this.entry, required this.onTap});

  final OnDeckEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                height: 110,
                child: ClipRRect(
                  borderRadius: BorderRadius.zero,
                  child: ArchiveThumbnail(
                    archive: Archive(id: entry.archiveId, title: entry.title),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Inter',
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${entry.currentPage} / ${entry.totalPages}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: LibrarySidebar._accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactOnDeckThumb extends StatelessWidget {
  const _CompactOnDeckThumb({required this.entry, required this.onTap});

  final OnDeckEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Ink(
          width: 44,
          height: 60,
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.border, width: 0.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.zero,
            child: ArchiveThumbnail(
              archive: Archive(id: entry.archiveId, title: entry.title),
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarActionTile extends StatelessWidget {
  const _SidebarActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: LibrarySidebar._panel,
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.textSecondary),
              const SizedBox(width: 10),
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontFamily: 'Inter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarIconButton extends StatelessWidget {
  const _SidebarIconButton({
    required this.icon,
    required this.onTap,
    this.accent,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: accent ?? LibrarySidebar._panel,
      child: InkWell(
        onTap: onTap,
        mouseCursor: onTap == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            icon,
            size: 20,
            color: accent == null
                ? AppTheme.textSecondary
                : LibrarySidebar._accentForeground,
          ),
        ),
      ),
    );
  }
}

class _Scrollbarless extends StatelessWidget {
  const _Scrollbarless({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: child,
    );
  }
}
