import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/pages/player/controller/player_super_resolution.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/bean/settings/settings_list.dart';

class SuperResolutionSettings extends StatefulWidget {
  const SuperResolutionSettings({super.key});

  @override
  State<SuperResolutionSettings> createState() =>
      _SuperResolutionSettingsState();
}

class _SuperResolutionSettingsState extends State<SuperResolutionSettings> {
  late SuperResolutionMode superResolutionMode;
  late int mpvHdrTargetPeak;
  late SuperResolutionShader superResolutionShader;

  @override
  void initState() {
    super.initState();
    superResolutionMode = SuperResolutionMode.fromStorageValue(
      GStorage.getSetting<int>(SettingsKeys.defaultSuperResolutionMode),
    );
    superResolutionShader = SuperResolutionShader.fromStorageValue(
      GStorage.getSetting<int>(SettingsKeys.superResolutionShader),
    );
    if (!superResolutionMode.supported) {
      superResolutionMode = SuperResolutionMode.off;
    }
    mpvHdrTargetPeak = GStorage.getSetting<int>(
      SettingsKeys.mpvHdrTargetPeak,
    ).clamp(100, 10000).toInt();
  }

  Future<void> _editMpvHdrTargetPeak() async {
    final controller = TextEditingController(text: mpvHdrTargetPeak.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('MPV HDR 峰值亮度'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            suffixText: 'nit',
            helperText: '显示器 HDR 峰值亮度，范围 100–10000 nit',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = int.tryParse(controller.text);
              if (value != null && value >= 100 && value <= 10000) {
                Navigator.pop(context, value);
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null) return;
    await GStorage.putSetting<int>(SettingsKeys.mpvHdrTargetPeak, result);
    if (mounted) setState(() => mpvHdrTargetPeak = result);
  }

  @override
  Widget build(BuildContext context) {
    final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final hint = Text(
      Platform.isAndroid ? '需要开启硬件解码，仍不生效时将视频渲染器切换为 gpu' : '需要开启硬件解码',
    );
    return SettingsDetailScaffold(
      title: const Text('超分辨率'),
      body: SettingsList(
        maxWidth: 1000,
        sections: [
          SettingsRadioSection<SuperResolutionMode>(
            title: Text('档位'),
            bottomInfo: SuperResolutionShader.selectable ? null : hint,
            groupValue: superResolutionMode,
            onChanged: (SuperResolutionMode? value) {
              if (value == null) return;
              GStorage.putSetting<int>(
                SettingsKeys.defaultSuperResolutionMode,
                value.storageValue,
              );
              setState(() {
                superResolutionMode = value;
              });
            },
            tiles: [
              for (final mode in SuperResolutionMode.values.where(
                (mode) => mode.supported,
              ))
                SettingsTile<SuperResolutionMode>.radioTile(
                  title: Text(mode.label),
                  description: mode.description == null
                      ? null
                      : Text(mode.description!),
                  radioValue: mode,
                ),
            ],
          ),
          if (SuperResolutionShader.selectable)
            SettingsRadioSection<SuperResolutionShader>(
              title: Text('着色器'),
              bottomInfo: hint,
              groupValue: superResolutionShader,
              onChanged: (SuperResolutionShader? value) {
                if (value == null) return;
                GStorage.putSetting<int>(
                  SettingsKeys.superResolutionShader,
                  value.storageValue,
                );
                setState(() {
                  superResolutionShader = value;
                });
              },
              tiles: [
                for (final shader in SuperResolutionShader.values)
                  SettingsTile<SuperResolutionShader>.radioTile(
                    title: Text(shader.label),
                    description: Text(shader.description),
                    radioValue: shader,
                  ),
              ],
            ),
          if (Platform.isWindows || Platform.isAndroid)
            SettingsSection(
              title: Text('HDR 映射', style: TextStyle(fontFamily: fontFamily)),
              tiles: [
                SettingsTile(
                  onPressed: (_) => _editMpvHdrTargetPeak(),
                  title: Text(
                    'MPV HDR 峰值亮度',
                    style: TextStyle(fontFamily: fontFamily),
                  ),
                  description: Text(
                    'Windows 使用此值；Android 优先使用系统报告的显示器亮度。',
                    style: TextStyle(fontFamily: fontFamily),
                  ),
                  value: Text(
                    '$mpvHdrTargetPeak nit',
                    style: TextStyle(fontFamily: fontFamily),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
