import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../api/kami_dl_client.dart';
import 'nhentai_search_modal.dart';

class DownloadPanel extends StatefulWidget {
  const DownloadPanel({
    super.key,
    required this.isOpen,
    required this.onClose,
  });

  final bool isOpen;
  final VoidCallback onClose;

  @override
  State<DownloadPanel> createState() => _DownloadPanelState();
}

class _DownloadPanelState extends State<DownloadPanel> {
  static const double _width = 220;
  static const _statusPollInterval = Duration(seconds: 2);
  static const _background = Color(0xFF1A1A1A);
  static const _dark = Color(0xFF0F0F0F);
  static const _cyan = Color(0xFF00E5FF);
  static const _white = Color(0xFFFFFFFF);
  static const _muted = Color(0xFF666666);
  static const _failed = Color(0xFFFF5252);

  final KamiDlClient _kamiDlClient = KamiDlClient();
  Timer? _statusTimer;
  bool _isStarting = false;
  bool _isPausing = false;
  bool _isClearingFailed = false;
  bool _isLoadingStatus = false;
  bool _isReachable = true;
  List<_DownloadQueueJob> _jobs = const <_DownloadQueueJob>[];
  _DownloadActiveProgress? _activeProgress;

  @override
  void initState() {
    super.initState();
    if (widget.isOpen) {
      _startPolling();
    }
  }

  @override
  void didUpdateWidget(covariant DownloadPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen == oldWidget.isOpen) {
      return;
    }
    if (widget.isOpen) {
      _startPolling();
    } else {
      _stopPolling();
    }
  }

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }

  void _startPolling() {
    _statusTimer?.cancel();
    setState(() {
      _isLoadingStatus = true;
      _isReachable = true;
    });
    unawaited(_refreshStatus());
    _statusTimer = Timer.periodic(_statusPollInterval, (_) {
      unawaited(_refreshStatus());
    });
  }

  void _stopPolling() {
    _statusTimer?.cancel();
    _statusTimer = null;
  }

  Future<Map<String, dynamic>?> _fetchStatus() async {
    debugPrint('kami-dl health check: GET ${_kamiDlClient.statusUrl}');
    try {
      final status = await _kamiDlClient.getStatus();
      if (status == null) {
        debugPrint('kami-dl health check failed');
        return null;
      }
      return status;
    } catch (error) {
      debugPrint('kami-dl health check failed: $error');
      return null;
    }
  }

  Future<void> _refreshStatus() async {
    final statusResponse = await _fetchStatus();
    if (statusResponse == null) {
      if (!mounted) {
        return;
      }
      setState(() {
        _jobs = const <_DownloadQueueJob>[];
        _activeProgress = null;
        _isReachable = false;
        _isLoadingStatus = false;
      });
      return;
    }

    try {
      final jobsPayload = statusResponse['jobs'];
      final jobs = _decodeJsonList(
        jobsPayload,
      ).map(_DownloadQueueJob.fromJson).toList(growable: false);
      final activeProgress = _DownloadActiveProgress.fromStatusJson(
        statusResponse,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _jobs = jobs;
        _activeProgress = activeProgress;
        _isReachable = true;
        _isLoadingStatus = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _jobs = const <_DownloadQueueJob>[];
        _activeProgress = null;
        _isReachable = false;
        _isLoadingStatus = false;
      });
    }
  }

  Future<void> _startQueue() async {
    if (_isStarting) {
      return;
    }

    setState(() {
      _isStarting = true;
    });

    try {
      await _kamiDlClient.startQueue();
      await _refreshStatus();
    } catch (error) {
      if (mounted) {
        _showStatusSnackBar(
          error.toString().replaceFirst('DioException: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isStarting = false;
        });
      }
    }
  }

  Future<void> _pauseQueue() async {
    if (_isPausing) {
      return;
    }

    setState(() {
      _isPausing = true;
    });

    try {
      await _kamiDlClient.pauseQueue();
      await _refreshStatus();
    } catch (error) {
      if (mounted) {
        _showStatusSnackBar(
          error.toString().replaceFirst('DioException: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPausing = false;
        });
      }
    }
  }

  Future<void> _clearFailed() async {
    if (_isClearingFailed) {
      return;
    }

    setState(() {
      _isClearingFailed = true;
    });

    try {
      await _kamiDlClient.clearFailed();
      await _refreshStatus();
    } catch (error) {
      if (mounted) {
        _showStatusSnackBar(
          error.toString().replaceFirst('DioException: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isClearingFailed = false;
        });
      }
    }
  }

  Future<void> _cancelJob(String id) async {
    try {
      await _kamiDlClient.cancelJob(id);
      await _refreshStatus();
    } catch (error) {
      if (mounted) {
        _showStatusSnackBar(
          error.toString().replaceFirst('DioException: ', ''),
          isError: true,
        );
      }
    }
  }

  Future<void> _retryJob(String id) async {
    try {
      await _kamiDlClient.retryJob(id);
      await _refreshStatus();
    } catch (error) {
      if (mounted) {
        _showStatusSnackBar(
          error.toString().replaceFirst('DioException: ', ''),
          isError: true,
        );
      }
    }
  }

  void _showStatusSnackBar(String message, {required bool isError}) {
    if (!mounted || message.trim().isEmpty) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final mediaQuery = MediaQuery.of(context);
    final rightMargin = 20.0 + mediaQuery.padding.right;
    final bottomMargin = 20.0 + mediaQuery.padding.bottom;
    final availableWidth = mediaQuery.size.width - rightMargin - 16;
    final toastWidth = availableWidth > 280 ? 280.0 : availableWidth;
    final computedLeftMargin = mediaQuery.size.width - toastWidth - rightMargin;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          dismissDirection: DismissDirection.down,
          duration: const Duration(seconds: 2),
          elevation: 0,
          margin: EdgeInsets.only(
            left: computedLeftMargin < 16 ? 16 : computedLeftMargin,
            right: rightMargin,
            bottom: bottomMargin,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          backgroundColor: _background,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          content: Text(
            message,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: IgnorePointer(
        ignoring: !widget.isOpen,
        child: AnimatedSlide(
          offset: widget.isOpen ? Offset.zero : const Offset(-1, 0),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: SizedBox(
            width: _width,
            child: _DownloadPanelBody(),
          ),
        ),
      ),
    );
  }
}

class _DownloadPanelBody extends StatelessWidget {
  const _DownloadPanelBody();

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_DownloadPanelState>()!;
    final jobs = state._jobs
        .map((job) => job.mergedWith(state._activeProgress))
        .toList(growable: false);
    final hasFailedJobs = jobs.any((job) => job.normalizedStatus == 'failed');

    return ColoredBox(
      color: _DownloadPanelState._background,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
              child: Row(
                children: [
                  Text(
                    'Download',
                    style: GoogleFonts.inter(
                      color: _DownloadPanelState._white,
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const Spacer(),
                  _DownloadPanelIconButton(
                    icon: Icons.search,
                    onPressed: () {
                      showDialog<void>(
                        context: context,
                        builder: (_) => const NhentaiSearchModal(),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  _DownloadPanelIconButton(
                    icon: Icons.close,
                    onPressed: state.widget.onClose,
                  ),
                ],
              ),
            ),
            Expanded(child: state._buildJobList(jobs)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                children: [
                  if (hasFailedJobs) ...[
                    SizedBox(
                      width: double.infinity,
                      child: _DownloadPanelTextAction(
                        label: 'Clear failed',
                        onPressed: state._isClearingFailed
                            ? null
                            : state._clearFailed,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: _DownloadPanelButton(
                      label: state._isStarting ? 'Starting...' : 'Start',
                      backgroundColor: _DownloadPanelState._cyan,
                      textColor: _DownloadPanelState._dark,
                      onPressed: state._isStarting ? null : state._startQueue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: _DownloadPanelButton(
                      label: state._isPausing ? 'Pausing...' : 'Pause',
                      backgroundColor: _DownloadPanelState._background,
                      textColor: _DownloadPanelState._muted,
                      onPressed: state._isPausing ? null : state._pauseQueue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on _DownloadPanelState {
  Widget _buildJobList(List<_DownloadQueueJob> jobs) {
    if (_isLoadingStatus) {
      return const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: _DownloadPanelState._cyan,
            backgroundColor: _DownloadPanelState._dark,
          ),
        ),
      );
    }

    if (!_isReachable) {
      return Center(
        child: Text(
          'Downloader not running',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: _DownloadPanelState._muted,
            fontSize: 12,
          ),
        ),
      );
    }

    if (jobs.isEmpty) {
      return Center(
        child: Text(
          'No queued downloads',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: _DownloadPanelState._muted,
            fontSize: 12,
          ),
        ),
      );
    }

    return _Scrollbarless(
      child: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: jobs.length,
        itemBuilder: (context, index) {
          final job = jobs[index];
          return _DownloadQueueJobRow(
            job: job,
            onCancel: () => _cancelJob(job.id),
            onRetry: () => _retryJob(job.id),
          );
        },
      ),
    );
  }
}

List<Map<String, dynamic>> _decodeJsonList(Object? data) {
  if (data is List) {
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }
  if (data is String) {
    final decoded = jsonDecode(data);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(growable: false);
    }
  }
  return const <Map<String, dynamic>>[];
}

class _DownloadActiveProgress {
  const _DownloadActiveProgress({
    required this.id,
    required this.title,
    required this.status,
    required this.progress,
  });

  final String id;
  final String title;
  final String status;
  final double? progress;

  factory _DownloadActiveProgress.fromStatusJson(Map<String, dynamic> json) {
    final progressRaw = json['progress'];
    if (progressRaw is! Map) {
      return const _DownloadActiveProgress(
        id: '',
        title: '',
        status: '',
        progress: null,
      );
    }

    final progressJson = Map<String, dynamic>.from(progressRaw);
    final rawPercentage = progressJson['percentage'];
    double? progress;
    if (rawPercentage is num) {
      progress = (rawPercentage.toDouble() / 100).clamp(0.0, 1.0);
    } else {
      final parsed = double.tryParse(rawPercentage?.toString() ?? '');
      if (parsed != null) {
        progress = (parsed / 100).clamp(0.0, 1.0);
      }
    }

    return _DownloadActiveProgress(
      id: (progressJson['gallery_id'] ?? '').toString().trim(),
      title: (progressJson['title'] ?? '').toString().trim(),
      status: (progressJson['status'] ?? '').toString().trim(),
      progress: progress,
    );
  }
}

class _DownloadQueueJob {
  const _DownloadQueueJob({
    required this.id,
    required this.title,
    required this.status,
    required this.progress,
  });

  final String id;
  final String title;
  final String status;
  final double? progress;

  String get displayTitle {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isNotEmpty) {
      return normalizedTitle;
    }
    return id;
  }

  String get normalizedStatus => status.trim().toLowerCase();

  factory _DownloadQueueJob.fromJson(Map<String, dynamic> json) {
    final rawPercentage = json['percentage'];
    double? progress;
    if (rawPercentage is num) {
      progress = (rawPercentage.toDouble() / 100).clamp(0.0, 1.0);
    } else {
      final parsed = double.tryParse(rawPercentage?.toString() ?? '');
      if (parsed != null) {
        progress = (parsed / 100).clamp(0.0, 1.0);
      }
    }

    return _DownloadQueueJob(
      id: (json['id'] ?? json['gallery_id'] ?? '').toString().trim(),
      title: (json['title'] ?? '').toString().trim(),
      status: (json['status'] ?? 'pending').toString().trim(),
      progress: progress,
    );
  }

  _DownloadQueueJob copyWith({
    String? title,
    String? status,
    double? progress,
  }) {
    return _DownloadQueueJob(
      id: id,
      title: title ?? this.title,
      status: status ?? this.status,
      progress: progress ?? this.progress,
    );
  }

  _DownloadQueueJob mergedWith(_DownloadActiveProgress? activeProgress) {
    if (activeProgress == null ||
        activeProgress.id.isEmpty ||
        activeProgress.id != id) {
      return this;
    }

    return copyWith(
      title: activeProgress.title.isEmpty ? title : activeProgress.title,
      status: activeProgress.status.isEmpty ? status : activeProgress.status,
      progress: activeProgress.progress,
    );
  }
}

class _DownloadQueueJobRow extends StatelessWidget {
  const _DownloadQueueJobRow({
    required this.job,
    required this.onCancel,
    required this.onRetry,
  });

  final _DownloadQueueJob job;
  final VoidCallback onCancel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (job.normalizedStatus) {
      'downloading' => _DownloadPanelState._cyan,
      'failed' => _DownloadPanelState._failed,
      _ => _DownloadPanelState._muted,
    };
    final showCancel = job.normalizedStatus == 'pending' ||
        job.normalizedStatus == 'downloading';
    final showRetry = job.normalizedStatus == 'failed';

    return SizedBox(
      height: 44,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: statusColor,
                shape: BoxShape.circle,
              ),
              child: const SizedBox(width: 8, height: 8),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                job.displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: _DownloadPanelState._white,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (showCancel)
              _DownloadPanelHoverIconButton(
                icon: Icons.close,
                onPressed: onCancel,
              )
            else if (showRetry)
              _DownloadPanelHoverIconButton(
                icon: Icons.refresh,
                onPressed: onRetry,
              )
            else
              const SizedBox(width: 20, height: 20),
          ],
        ),
      ),
    );
  }
}

class _DownloadPanelIconButton extends StatelessWidget {
  const _DownloadPanelIconButton({
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 24,
          height: 24,
          child: Icon(
            icon,
            size: 16,
            color: _DownloadPanelState._muted,
          ),
        ),
      ),
    );
  }
}

class _DownloadPanelHoverIconButton extends StatefulWidget {
  const _DownloadPanelHoverIconButton({
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  State<_DownloadPanelHoverIconButton> createState() =>
      _DownloadPanelHoverIconButtonState();
}

class _DownloadPanelHoverIconButtonState
    extends State<_DownloadPanelHoverIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 20,
          height: 20,
          child: Icon(
            widget.icon,
            size: 16,
            color: _hovered
                ? _DownloadPanelState._white
                : _DownloadPanelState._muted,
          ),
        ),
      ),
    );
  }
}

class _DownloadPanelTextAction extends StatelessWidget {
  const _DownloadPanelTextAction({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: onPressed == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: _DownloadPanelState._muted,
              fontSize: 12,
              fontWeight: FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _DownloadPanelButton extends StatelessWidget {
  const _DownloadPanelButton({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    required this.onPressed,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: onPressed == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: ColoredBox(
          color: backgroundColor,
          child: SizedBox(
            height: 36,
            child: Center(
              child: Text(
                label,
                style: GoogleFonts.inter(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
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
