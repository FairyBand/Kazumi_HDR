import 'dart:io';

enum SuperResolutionMode {
  off(
    storageValue: 1,
    label: '关闭',
  ),
  efficiency(
    storageValue: 2,
    label: '效率档',
    description: 'Anime4K S/M 模型，开销较低',
  ),
  quality(
    storageValue: 3,
    label: '质量档',
    description: '默认启用基于Anime4K的超分辨率 (质量优先)',
  ),
  mpvHdr(
    storageValue: 4,
    label: 'MPV HDR',
    description: '使用 MPV HDR 映射输出，适用于 Windows 与 Android HDR 显示器',
  ),
  mpvHdrEfficiency(
    storageValue: 5,
    label: 'MPV HDR + 效率档',
    description: 'MPV HDR 映射与 Anime4K 效率档',
  ),
  mpvHdrQuality(
    storageValue: 6,
    label: 'MPV HDR + 质量档',
    description: 'MPV HDR 映射与 Anime4K 质量档',
  );

  const SuperResolutionMode({
    required this.storageValue,
    required this.label,
    this.description,
  });

  final int storageValue;
  final String label;
  final String? description;

  bool get isHdr => switch (this) {
    mpvHdr || mpvHdrEfficiency || mpvHdrQuality => true,
    _ => false,
  };

  bool get supported => !isHdr || Platform.isWindows || Platform.isAndroid;

  static SuperResolutionMode fromStorageValue(int value) {
    return SuperResolutionMode.values.firstWhere(
      (mode) => mode.storageValue == value,
      orElse: () => SuperResolutionMode.off,
    );
  }
}

enum SuperResolutionShader {
  fragment(
    storageValue: 1,
    label: '片段着色器',
    description: 'Anime4K 原版，兼容性最好',
  ),
  compute(
    storageValue: 2,
    label: '计算着色器',
    description: '画面与原版一致，通常更快',
  );

  const SuperResolutionShader({
    required this.storageValue,
    required this.label,
    required this.description,
  });

  final int storageValue;
  final String label;
  final String description;

  /// Compute variants are offered on Windows, Linux, and Android.
  static bool get selectable =>
      Platform.isWindows || Platform.isLinux || Platform.isAndroid;

  static SuperResolutionShader fromStorageValue(int value) {
    if (!selectable) {
      return SuperResolutionShader.fragment;
    }
    return SuperResolutionShader.values.firstWhere(
      (shader) => shader.storageValue == value,
      orElse: () => SuperResolutionShader.fragment,
    );
  }
}
