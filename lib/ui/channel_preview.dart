import 'dart:async';

import 'package:flutter/material.dart';

import '../epg/epg.dart';
import '../models.dart';
import 'preview.dart';
import 'theme.dart';
import 'widgets.dart';

/// Side pane of the Live TV channel list: a live preview of the selected
/// channel, what's on now and what's coming up, and a Watch button.
///
/// The pane plays the preview while it is on screen. [preview] belongs to the
/// home screen, which shares it with the guide, frees it when previews are
/// turned off, and stops it before opening the full-screen player.
class ChannelPreviewPane extends StatefulWidget {
  const ChannelPreviewPane({
    super.key,
    required this.preview,
    required this.item,
    required this.epg,
    required this.favorite,
    required this.onWatch,
    required this.onFavorite,
    required this.onClose,
  });

  final PreviewPlayer preview;
  final MediaItem? item;
  final Epg? epg;
  final bool favorite;
  final VoidCallback onWatch;
  final VoidCallback onFavorite;
  final VoidCallback onClose;

  @override
  State<ChannelPreviewPane> createState() => _ChannelPreviewPaneState();
}

class _ChannelPreviewPaneState extends State<ChannelPreviewPane> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // After the frame, so the guide (if that's what this replaced) has stopped
    // the shared preview first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final item = widget.item;
      if (mounted && item != null) widget.preview.schedule(item, delay: const Duration(milliseconds: 300));
    });
    // Keep the progress bar and "up next" moving.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(ChannelPreviewPane old) {
    super.didUpdateWidget(old);
    final item = widget.item;
    if (item?.key == old.item?.key) return;
    if (item == null) {
      widget.preview.stop();
    } else {
      widget.preview.schedule(item);
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    widget.preview.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Container(
      color: panel,
      child: FocusTraversalGroup(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Preview', style: TextStyle(color: muted, fontSize: 12, letterSpacing: 0.4)),
                ),
                IconButton(
                  tooltip: 'Hide preview (P)',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.close, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            PreviewVideo(
              preview: widget.preview,
              placeholder: item == null
                  ? 'Select a channel'
                  : item.sources.isEmpty
                  ? 'No stream for this channel'
                  : 'Loading preview…',
            ),
            if (item != null) ..._details(context, item),
          ],
        ),
      ),
    );
  }

  List<Widget> _details(BuildContext context, MediaItem item) {
    final now = DateTime.now();
    final epg = widget.epg;
    final on = epg?.nowFor(item, now);
    final next = epg == null
        ? const <Programme>[]
        : epg.between(item, now, now.add(const Duration(hours: 12))).where((p) => p != on).take(3).toList();
    return [
      const SizedBox(height: 14),
      Row(
        children: [
          Logo(item, size: 40),
          const SizedBox(width: 10),
          if (item.number != null) ...[
            Text('${item.number}', style: const TextStyle(color: muted)),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (on == null)
        Text(
          epg == null ? 'No guide loaded' : 'No programme information',
          style: const TextStyle(color: muted),
        )
      else ...[
        const Text(
          'ON NOW',
          style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          on.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          '${formatTime(context, on.start)} – ${formatTime(context, on.stop)}'
          ' · ${_left(on.stop.difference(now))}',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: LinearProgressIndicator(value: on.progressAt(now), minHeight: 3, backgroundColor: line),
        ),
        if (on.description != null) ...[
          const SizedBox(height: 10),
          Text(
            on.description!,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFC5C9D2), height: 1.35),
          ),
        ],
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: item.playable ? widget.onWatch : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Watch'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: widget.favorite ? 'Remove from favorites' : 'Add to favorites',
            onPressed: widget.onFavorite,
            icon: Icon(
              widget.favorite ? Icons.star : Icons.star_border,
              color: widget.favorite ? star : muted,
            ),
          ),
        ],
      ),
      if (next.isNotEmpty) ...[
        const SizedBox(height: 18),
        const Text(
          'UP NEXT',
          style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        for (final p in next)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    formatTime(context, p.start),
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                ),
                Expanded(
                  child: Text(
                    p.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
      ],
    ];
  }

  static String _left(Duration d) {
    final m = d.inMinutes;
    if (m < 1) return 'ending';
    if (m < 60) return '$m min left';
    final h = m ~/ 60, r = m % 60;
    return r == 0 ? '${h}h left' : '${h}h ${r}m left';
  }
}
