import 'package:flutter/material.dart';

import '../models/lyric_ast.dart';
import '../services/ass_exporter.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'ass_preview_screen.dart';

import '../services/font_service.dart';
import 'package:file_picker/file_picker.dart';

enum AssPagingMode { auto2Lines, emptyLineDelimited }

class SingerColorInfo {
  String prefix;
  Color primaryColor;
  Color edgeColor;
  SingerColorInfo(this.prefix, this.primaryColor, this.edgeColor);
}

class AssExportSettings {
  final String fontName;
  final String? customFontPath;
  final List<SingerColorInfo> singerColors;
  final Color primaryColor;
  final int fontSize;
  final AssPagingMode pagingMode;
  final int interludeThresholdSeconds;
  final double visualGapMultiplier;
  final Color edgeColor;
  final int outlineWidth;

  AssExportSettings({
    required this.fontName,
    this.customFontPath,
    required this.singerColors,
    required this.primaryColor,
    required this.fontSize,
    required this.pagingMode,
    required this.interludeThresholdSeconds,
    required this.visualGapMultiplier,
    required this.edgeColor,
    required this.outlineWidth,
  });
}

class AssExportScreen extends StatefulWidget {
  final Widget? drawer;
  final Future<void> Function(AssExportSettings settings) onExport;
  final Future<void> Function(AssExportSettings settings)? onExportVideo;
  final String? mediaFilePath;
  final LyricDocument? document;

  const AssExportScreen({
    super.key,
    this.drawer,
    required this.onExport,
    this.onExportVideo,
    this.mediaFilePath,
    this.document,
  });

  @override
  State<AssExportScreen> createState() => _AssExportScreenState();
}

class _AssExportScreenState extends State<AssExportScreen> {
  String? _customFontPath;
  List<SingerColorInfo> _singerColors = [];
  Color _selectedColor = const Color(0xFF0000AF);
  Color _edgeColor = const Color(0xFF96BFFF); // default: 150, 191, 255
  double _fontSize = 85.0;
  double _outlineWidth = 7.0;
  AssPagingMode _pagingMode = AssPagingMode.auto2Lines;
  double _interludeThreshold = 10.0;
  double _visualGapMultiplier = 4.0;
  late TextEditingController _fontController;
  bool _isExporting = false;

  final List<Color> _presetColors = [
    const Color(0xFF0000AF), // Blue (0, 0, 175)
    const Color(0xFFEB0000), // Red
    const Color(0xFFFF7031), // Orange
  ];

  final List<Color> _presetEdgeColors = [
    const Color(0xFF96BFFF), // Blue (150, 191, 255)
    const Color(0xFFE19696), // Red (225, 150, 150)
    const Color(0xFFFFFF96), // Yellow (255, 255, 150)
  ];

  @override
  void initState() {
    super.initState();
    _fontController = TextEditingController(text: 'Kosugi Maru');
  }

  @override
  void dispose() {
    _fontController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: widget.drawer,
      appBar: AppBar(
        title: const Text('导出 ASS'),
        actions: [
          IconButton(
            onPressed: (widget.mediaFilePath == null || widget.document == null)
                ? null
                : _previewAss,
            icon: const Icon(Icons.play_circle_outline),
            tooltip: '预览',
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _isExporting ? null : _showExportOptions,
            icon: _isExporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download),
            tooltip: '导出',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '高亮色:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var color in _presetColors)
                  GestureDetector(
                    onTap: () => setState(() => _selectedColor = color),
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _selectedColor == color
                              ? Colors.white
                              : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: _selectedColor == color
                            ? [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.5),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                if (!_presetColors.contains(_selectedColor))
                  GestureDetector(
                    onTap: () => _showCustomColorDialog(true),
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _selectedColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: _selectedColor.withValues(alpha: 0.5),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.edit,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () => _showCustomColorDialog(true),
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(20),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.transparent, width: 3),
                      ),
                      child: const Icon(
                        Icons.palette_outlined,
                        size: 24,
                        color: Colors.white70,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 32),
            const Text(
              '发光色 (未唱边缘颜色):',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var color in _presetEdgeColors)
                  GestureDetector(
                    onTap: () => setState(() => _edgeColor = color),
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _edgeColor == color
                              ? Colors.white
                              : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: _edgeColor == color
                            ? [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.5),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                if (!_presetEdgeColors.contains(_edgeColor))
                  GestureDetector(
                    onTap: () => _showCustomColorDialog(false),
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _edgeColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: _edgeColor.withValues(alpha: 0.5),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.edit,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: () => _showCustomColorDialog(false),
                    child: Container(
                      margin: const EdgeInsets.only(right: 16),
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(20),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.transparent, width: 3),
                      ),
                      child: const Icon(
                        Icons.palette_outlined,
                        size: 24,
                        color: Colors.white70,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 32),
            const Text(
              '演唱者分色',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            const Text(
              '为不同前缀的演唱者行设置专属高亮色和发光色。匹配时优先匹配长前缀。不包含前缀或未能匹配的行将使用默认主题色。',
              style: TextStyle(fontSize: 13, color: Colors.white54),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < _singerColors.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                          hintText: '前缀 (如: ◆●)',
                        ),
                        controller: TextEditingController(text: _singerColors[i].prefix)
                          ..selection = TextSelection.collapsed(offset: _singerColors[i].prefix.length),
                        onChanged: (val) {
                          _singerColors[i].prefix = val;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            Color? newColor = await _showColorPickerForSinger(_singerColors[i].primaryColor, true);
                            if (newColor != null) {
                              setState(() {
                                _singerColors[i].primaryColor = newColor;
                              });
                            }
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: _singerColors[i].primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Column(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            Color? newColor = await _showColorPickerForSinger(_singerColors[i].edgeColor, false);
                            if (newColor != null) {
                              setState(() {
                                _singerColors[i].edgeColor = newColor;
                              });
                            }
                          },
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: _singerColors[i].edgeColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.redAccent),
                      onPressed: () {
                        setState(() {
                          _singerColors.removeAt(i);
                        });
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _singerColors.add(SingerColorInfo('◆', const Color(0xFF0000AF), const Color(0xFF96BFFF)));
                });
              },
              icon: const Icon(Icons.add),
              label: const Text('添加演唱者颜色'),
            ),
            const SizedBox(height: 32),
            const Text(
              '字幕字体:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _fontController,
              readOnly: _customFontPath != null,
              decoration: InputDecoration(
                isDense: true,
                border: const OutlineInputBorder(),
                hintText: '字体名',
                filled: _customFontPath != null,
                fillColor: _customFontPath != null ? Colors.grey.withOpacity(0.2) : null,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('Kosugi Maru'),
                  onPressed: () {
                    setState(() {
                      _fontController.text = 'Kosugi Maru';
                    });
                  },
                ),
                  ActionChip(
                    label: const Text('BIZ UDPGothic'),
                    onPressed: () {
                      setState(() {
                        _fontController.text = 'BIZ UDPGothic';
                      });
                    },
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.file_open, size: 16),
                    label: Text(_customFontPath == null ? '选择本地字体' : '已选择: ${_customFontPath!.split(RegExp(r'[/\\]')).last}'),
                    onPressed: _pickCustomFont,
                  ),
                  if (_customFontPath != null)
                    ActionChip(
                      avatar: const Icon(Icons.clear, size: 16),
                      label: const Text('清除'),
                      onPressed: () {
                        setState(() {
                          _customFontPath = null;
                          _fontController.text = 'Kosugi Maru';
                        });
                      },
                    ),
              ],
            ),
            const SizedBox(height: 32),
            Text(
              '基准字号: ${_fontSize.toInt()}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            Slider(
              value: _fontSize,
              min: 20,
              max: 200,
              divisions: 180,
              label: _fontSize.toInt().toString(),
              onChanged: (val) => setState(() => _fontSize = val),
            ),
            const SizedBox(height: 24),
            Text(
              '发光/描边宽度 (Outline): ${_outlineWidth.toInt()} px',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            Slider(
              value: _outlineWidth,
              min: 0,
              max: 30,
              divisions: 30,
              label: _outlineWidth.toInt().toString(),
              onChanged: (val) => setState(() => _outlineWidth = val),
            ),
            const SizedBox(height: 24),
            const Text(
              '分页排版方式:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<AssPagingMode>(
              value: _pagingMode,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(
                  value: AssPagingMode.auto2Lines,
                  child: Text('自动 2 行交错 (左上/右下)'),
                ),
                DropdownMenuItem(
                  value: AssPagingMode.emptyLineDelimited,
                  child: Text('以空行为分隔按段落排版'),
                ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _pagingMode = val);
              },
            ),
            const SizedBox(height: 32),
            Text(
              '间奏提示阈值: ${_interludeThreshold.toInt()} 秒',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const Text(
              '当上下句间隔超过此时间时，将显示间奏倒计时',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            Slider(
              value: _interludeThreshold,
              min: 5,
              max: 60,
              divisions: 55,
              label: '${_interludeThreshold.toInt()}s',
              onChanged: (val) => setState(() => _interludeThreshold = val),
            ),
            const SizedBox(height: 24),
            Text(
              '同行字距 (Visual Gap): ${_visualGapMultiplier.toStringAsFixed(1)}x',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const Text(
              '调整双行/空行模式下的字间视觉间隙',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            Slider(
              value: _visualGapMultiplier,
              min: 0.0,
              max: 10.0,
              divisions: 20,
              label: '${_visualGapMultiplier.toStringAsFixed(1)}x',
              onChanged: (val) => setState(() => _visualGapMultiplier = val),
            ),
            const SizedBox(height: 80), // Padding for scrolling
          ],
        ),
      ),
    );
  }

  AssExportSettings _getCurrentSettings() {
    return AssExportSettings(
      fontName: _fontController.text.trim().isEmpty
          ? 'Kosugi Maru'
          : _fontController.text.trim(),
      customFontPath: _customFontPath,
      singerColors: _singerColors,
      primaryColor: _selectedColor,
      fontSize: _fontSize.toInt(),
      pagingMode: _pagingMode,
      interludeThresholdSeconds: _interludeThreshold.toInt(),
      visualGapMultiplier: _visualGapMultiplier,
      edgeColor: _edgeColor,
      outlineWidth: _outlineWidth.toInt(),
    );
  }

  bool _isVideo(String? path) {
    if (path == null) return false;
    final ext = path.split('.').last.toLowerCase();
    return ['mp4', 'mkv', 'avi', 'mov', 'flv', 'webm', 'wmv', 'ts', 'm4v'].contains(ext);
  }

  void _showExportOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final isVideo = _isVideo(widget.mediaFilePath);
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.description),
                title: const Text('仅导出 ASS 字幕文件'),
                subtitle: const Text('生成 .ass 文件供播放器或后期软件使用'),
                onTap: () {
                  Navigator.pop(ctx);
                  _executeExport(widget.onExport);
                },
              ),
              ListTile(
                leading: const Icon(Icons.movie_creation),
                title: const Text('压制并导出视频'),
                subtitle: Text(isVideo ? '使用 FFmpeg 将字幕硬压制到视频中' : '仅在导入视频时可用'),
                enabled: isVideo && widget.onExportVideo != null,
                onTap: () {
                  Navigator.pop(ctx);
                  if (widget.onExportVideo != null) {
                    _executeExport(widget.onExportVideo!);
                  }
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Future<void> _executeExport(Future<void> Function(AssExportSettings) exportFunc) async {
    setState(() {
      _isExporting = true;
    });

    final settings = _getCurrentSettings();

    try {
      await exportFunc(settings);
    } finally {
      if (mounted) {
        setState(() {
          _isExporting = false;
        });
      }
    }
  }

  Future<void> _previewAss() async {
    if (widget.mediaFilePath == null || widget.document == null) return;

    // Generate temp ASS file
    final settings = _getCurrentSettings();
    final assContent = await AssExporter.generateAss(
      widget.document!,
      settings,
    );

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/preview_temp.ass');
    await tempFile.writeAsString(assContent);

    String? fontSandboxDir;
    if (settings.customFontPath != null) {
      final fontService = FontService();
      await fontService.processAndSandboxFont(settings.customFontPath!);
      fontSandboxDir = await fontService.getSandboxFontsDir();
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AssPreviewScreen(
            mediaPath: widget.mediaFilePath!,
            assFilePath: tempFile.path,
            fontSandboxDir: fontSandboxDir,
          ),
        ),
      );
    }
  }

  Future<void> _showCustomColorDialog(bool isPrimary) async {
    String hexInput = '#';
    Color previewColor = isPrimary ? _selectedColor : _edgeColor;

    final result = await showDialog<Color>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isPrimary ? '自定义高亮色' : '自定义发光色'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    height: 60,
                    decoration: BoxDecoration(
                      color: previewColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'HEX 颜色代码',
                      hintText: '例如: #FF0000 或 FFAA00',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      hexInput = val.trim();
                      if (hexInput.startsWith('#')) {
                        hexInput = hexInput.substring(1);
                      }
                      if (hexInput.length == 6 || hexInput.length == 8) {
                        try {
                          final hex = hexInput.length == 6
                              ? 'FF$hexInput'
                              : hexInput;
                          final color = Color(int.parse(hex, radix: 16));
                          setDialogState(() {
                            previewColor = color;
                          });
                        } catch (_) {}
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(previewColor),
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null) {
      setState(() {
        if (isPrimary) {
          _selectedColor = result;
        } else {
          _edgeColor = result;
        }
      });
    }
  }
  Future<void> _pickCustomFont() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['ttf', 'otf'],
    );
    if (result != null && result.files.single.path != null) {
      try {
        final fontService = FontService();
        final internalName = await fontService.processAndSandboxFont(result.files.single.path!);
        setState(() {
          _customFontPath = result.files.single.path;
          _fontController.text = internalName;
        });
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('解析字体失败: $e')));
        }
      }
    }
  }

  Future<Color?> _showColorPickerForSinger(Color initialColor, bool isPrimary) async {
    String hexInput = '#';
    Color previewColor = initialColor;
    final presets = isPrimary ? _presetColors : _presetEdgeColors;

    return await showDialog<Color>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('自定义颜色'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: previewColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: previewColor.withValues(alpha: 0.5),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var color in presets)
                        GestureDetector(
                          onTap: () {
                            setDialogState(() {
                              previewColor = color;
                            });
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white24),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'HEX 颜色值',
                      hintText: '例: #FF0000',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      hexInput = val.trim();
                      if (hexInput.startsWith('#')) {
                        hexInput = hexInput.substring(1);
                      }
                      if (hexInput.length == 6 || hexInput.length == 8) {
                        try {
                          final hex = hexInput.length == 6
                              ? 'FF' + hexInput
                              : hexInput;
                          final color = Color(int.parse(hex, radix: 16));
                          setDialogState(() {
                            previewColor = color;
                          });
                        } catch (e) {
                          // ignore
                        }
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(null),
                  child: const Text('取消'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop(previewColor);
                  },
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
