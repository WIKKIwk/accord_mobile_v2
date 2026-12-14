import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../state/chat_audio_playback_controller.dart';
import '../../../../core/widgets/display/audio_progress_bar.dart';
import '../../../../core/localization/urdu_aware_text.dart';

class ChatVoiceMiniPlayer extends StatelessWidget {
  const ChatVoiceMiniPlayer({
    super.key,
    required this.playback,
  });

  final ChatAudioPlaybackController playback;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: playback,
      builder: (context, _) {
        final message = playback.currentMessage;
        if (message == null) return const SizedBox.shrink();

        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final duration = playback.currentDuration;
        final position = playback.position;
        final durationMs = duration.inMilliseconds;
        final total = playback.queueLength;
        final currentNumber = playback.queueIndex + 1;
        final queueLabel = total > 1 ? '  •  $currentNumber/$total' : '';
        final sender = message.senderDisplayName.trim().isEmpty
            ? 'Ovozli xabar'
            : message.senderDisplayName.trim();

        return Material(
          elevation: 2,
          shadowColor: Colors.black45,
          color: scheme.surfaceContainerHighest,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                child: Row(
                  children: [
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: playback.isPlaying ? 'Pauza' : 'Eshitish',
                      onPressed: playback.isLoading
                          ? null
                          : () => unawaited(playback.toggle(message)),
                      icon: playback.isLoading
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              playback.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 22,
                            ),
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  sender,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              UrduAwareText(
                                '${_voiceDuration(position.inMilliseconds)} / ${_voiceDuration(durationMs)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ],
                          ),
                          UrduAwareText(
                            'Ovozli xabar$queueLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      padding: EdgeInsets.zero,
                      tooltip: 'Yopish',
                      onPressed: () => unawaited(playback.stop()),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
                child: AudioProgressBar(
                  value: position.inMilliseconds.toDouble(),
                  max: durationMs.toDouble(),
                  compact: true,
                ),
              ),
              if (playback.error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      playback.error,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.error,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

String _voiceDuration(int milliseconds) {
  final duration = Duration(milliseconds: milliseconds);
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60);
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
