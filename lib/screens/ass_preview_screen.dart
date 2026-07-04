import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class AssPreviewScreen extends StatefulWidget {
  final String mediaPath;
  final String assFilePath;

  const AssPreviewScreen({
    super.key,
    required this.mediaPath,
    required this.assFilePath,
  });

  @override
  State<AssPreviewScreen> createState() => _AssPreviewScreenState();
}

class _AssPreviewScreenState extends State<AssPreviewScreen> {
  late final Player player;
  late final VideoController controller;

  @override
  void initState() {
    super.initState();
    
    // Force landscape and immersive mode
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    player = Player(configuration: const PlayerConfiguration(libass: true));
    controller = VideoController(player);

    _initPlayer();
  }

  Future<void> _initPlayer() async {
    await player.open(Media(widget.mediaPath));
    await player.setSubtitleTrack(SubtitleTrack.uri(Uri.file(widget.assFilePath).toString()));
    player.play();
  }

  @override
  void dispose() {
    // Restore orientations and UI mode
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: Video(
              controller: controller,
              controls: MaterialVideoControls,
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white, size: 32),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
