import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/pages/player/controller/player_models.dart';
import 'package:kazumi/pages/player/controller/player_super_resolution.dart';
import 'package:kazumi/services/video_source/video_source_format.dart';

void main() {
  test('HDR presets keep their saved IDs alongside Anime4K modes', () {
    expect(SuperResolutionMode.values.where((mode) => mode.isHdr), [
      SuperResolutionMode.mpvHdr,
      SuperResolutionMode.mpvHdrEfficiency,
      SuperResolutionMode.mpvHdrQuality,
    ]);
    for (final mode in SuperResolutionMode.values) {
      expect(SuperResolutionMode.fromStorageValue(mode.storageValue), mode);
    }
    expect(
      SuperResolutionMode.values
          .where((mode) => mode.isHdr)
          .map((mode) => mode.storageValue),
      [4, 5, 6],
    );
  });

  test('rebuilding playback for HDR keeps the resolved HLS format', () {
    const original = PlaybackInitParams(
      videoUrl: 'https://example.org/live',
      offset: 0,
      isLocalPlayback: false,
      videoSourceFormat: VideoSourceFormat.hls,
      bangumiId: 1,
      pluginName: 'test',
      episode: 2,
      danmakuEpisodeNumber: 2,
      httpHeaders: {'X-Test': '1'},
      adBlockerEnabled: false,
      episodeTitle: 'test',
      referer: 'https://example.org/',
      currentRoad: 0,
    );
    final resumed = original.copyWith(offset: 120);
    expect(resumed.offset, 120);
    expect(resumed.videoSourceFormat, VideoSourceFormat.hls);
    expect(resumed.httpHeaders, original.httpHeaders);
    expect(resumed.videoUrl, original.videoUrl);
  });
}
