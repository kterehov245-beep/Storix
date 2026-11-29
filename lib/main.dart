import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:glass_liquid_navbar/glass_liquid_navbar.dart';
import 'package:yandex_music/yandex_music.dart';
import 'package:webview_flutter/webview_flutter.dart';

// --- МОДЕЛЬ ---
class Track {
  final String title;
  final String artist;
  final String thumbnail;
  final String streamUrl;
  final Duration duration;

  Track({
    required this.title,
    required this.artist,
    required this.thumbnail,
    required this.streamUrl,
    required this.duration,
  });
}

void main() {
  runApp(const MyMusicApp());
}

class MyMusicApp extends StatelessWidget {
  const MyMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Storix',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F0C1B),
      ),
      home: const MainScreen(),
    );
  }
}

// --- ГЛАВНЫЙ ЭКРАН ---
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final AudioPlayer _player = AudioPlayer();
  int _currentIndex = 0;
  late PageController _pageController;
  String? _yandexToken;
  Track? _currentTrack;
  bool _isLoadingTrack = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _playTrack(Track track) async {
    setState(() {
      _currentTrack = track;
      _isLoadingTrack = true;
    });

    try {
      if (track.streamUrl.startsWith('http')) {
        await _player.setUrl(track.streamUrl);
        _player.play();
      } else {
        await _player.setFilePath(track.streamUrl);
        _player.play();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка воспроизведения: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingTrack = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          const AppBackground(),
          Positioned.fill(
            child: PageView(
              controller: _pageController,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              children: [
                HomeScreen(onPlay: _playTrack),
                const BrowseScreen(),
                LibraryScreen(onPlay: _playTrack),
                const FavoritesScreen(),
                _yandexToken == null
                    ? YandexAuthScreen(
                        onTokenReceived: (token) {
                          setState(() => _yandexToken = token);
                        },
                      )
                    : SearchScreen(
                        onPlay: _playTrack,
                        yandexToken: _yandexToken!,
                      ),
              ],
            ),
          ),
          
          // Мини-плеер
          if (_currentTrack != null)
            Positioned(
              left: 16, right: 16,
              bottom: 90 + MediaQuery.of(context).padding.bottom,
              child: GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(track: _currentTrack!, player: _player))),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                    child: Container(
                      height: 65,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white.withOpacity(0.3), width: 1.5),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: _currentTrack!.thumbnail.isNotEmpty
                                ? Image.network(_currentTrack!.thumbnail, width: 45, height: 45, fit: BoxFit.cover, errorBuilder: (c, e, s) => Container(color: Colors.grey, width: 45, height: 45))
                                : Container(color: Colors.grey, width: 45, height: 45, child: const Icon(Icons.music_note)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_currentTrack!.title, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
                                Text(_currentTrack!.artist, style: const TextStyle(color: Colors.white70, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          if (_isLoadingTrack)
                            const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          else
                            StreamBuilder<PlayerState>(
                              stream: _player.playerStateStream,
                              builder: (context, snapshot) {
                                final playing = snapshot.data?.playing ?? false;
                                return IconButton(
                                  icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 35, color: Colors.white),
                                  onPressed: () => playing ? _player.pause() : _player.play(),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: LiquidGlassNavbar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
          _pageController.jumpToPage(index);
        },
        items: const [
          LiquidNavItem(icon: Icons.home_rounded, label: 'Главная'),
          LiquidNavItem(icon: Icons.grid_view_rounded, label: 'Обзор'),
          LiquidNavItem(icon: Icons.folder_rounded, label: 'Библиотека'),
          LiquidNavItem(icon: Icons.star_rounded, label: 'Избранное'),
          LiquidNavItem(icon: Icons.search_rounded, label: 'Поиск'),
        ],
      ),
    );
  }
}

// --- ФОН ---
class AppBackground extends StatelessWidget {
  const AppBackground({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0F0C1B),
      child: Stack(
        children: [
          Positioned(top: -100, left: -100, child: Container(width: 400, height: 400, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.deepPurple.withOpacity(0.2)))),
          Positioned(bottom: 50, right: -100, child: Container(width: 400, height: 400, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.blueAccent.withOpacity(0.15)))),
        ],
      ),
    );
  }
}

// --- ЭКРАН АВТОРИЗАЦИИ ---
class YandexAuthScreen extends StatefulWidget {
  final Function(String token) onTokenReceived;
  const YandexAuthScreen({super.key, required this.onTokenReceived});

  @override
  State<YandexAuthScreen> createState() => _YandexAuthScreenState();
}

class _YandexAuthScreenState extends State<YandexAuthScreen> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onUrlChange: (UrlChange change) {
            final url = change.url;
            if (url != null && url.contains('access_token=')) {
              final token = Uri.parse(url).fragment.split('access_token=')[1].split('&')[0];
              widget.onTokenReceived(token);
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(
        'https://oauth.yandex.ru/authorize?response_type=token&client_id=23cabbbdc6cd418abb4b39c32c41195d',
      ));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(20.0),
            child: Text('Вход в Яндекс.Музыку', style: TextStyle(fontSize: 20, color: Colors.white, fontWeight: FontWeight.bold)),
          ),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}

// --- ПОИСК ---
class SearchScreen extends StatefulWidget {
  final Function(Track) onPlay;
  final String yandexToken;
  const SearchScreen({super.key, required this.onPlay, required this.yandexToken});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  late final YandexMusic _ym;
  List<Track> _results = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _ym = YandexMusic(token: widget.yandexToken);
  }

  Future<void> _search(String query) async {
    if (query.isEmpty) return;
    setState(() { _isLoading = true; _results = []; });

    try {
      final searchResult = await _ym.search.tracks(query, 0);
      final List results = searchResult['results'] ?? [];

      List<Track> foundTracks = [];

      for (var item in results) {
        try {
          final trackId = item['id'].toString();
          
          // Получаем список объектов с информацией о скачивании
          final downloadInfoList = await _ym.tracks.getTrackDownloadInfo(trackId);
          
          // Проверяем, что список не пустой и берем первый объект
          if (downloadInfoList != null && downloadInfoList.isNotEmpty) {
            final downloadInfo = downloadInfoList.first;
            final directLink = downloadInfo.directLink;
            
            if (directLink != null) {
              final artists = item['artists']?.map((a) => a['name']).join(', ') ?? 'Неизвестен';
              String coverUrl = '';
              if (item['coverUri'] != null) {
                 coverUrl = 'https://' + item['coverUri'].toString().replaceAll('%%', '400x400');
              }

              foundTracks.add(Track(
                title: item['title'] ?? 'Без названия',
                artist: artists,
                thumbnail: coverUrl,
                streamUrl: directLink, // Берем прямую ссылку
                duration: Duration(milliseconds: item['durationMs'] ?? 0),
              ));
            }
          }
        } catch (e) {
          debugPrint('Ошибка трека: $e');
        }
      }
      setState(() => _results = foundTracks);
    } catch (e) {
      debugPrint('Ошибка поиска: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 180),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: TextField(
                controller: _controller,
                onSubmitted: _search,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Поиск в Яндекс.Музыке...',
                  hintStyle: const TextStyle(color: Colors.white54),
                  prefixIcon: const Icon(Icons.search, color: Colors.white54),
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.1),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
            ),
            if (_isLoading) const CircularProgressIndicator(color: Colors.blueAccent),
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final track = _results[index];
                  return ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: track.thumbnail.isNotEmpty
                          ? Image.network(track.thumbnail, width: 50, height: 50, fit: BoxFit.cover, errorBuilder: (c, e, s) => Container(color: Colors.grey, width: 50, height: 50, child: const Icon(Icons.music_note)))
                          : Container(color: Colors.grey, width: 50, height: 50, child: const Icon(Icons.music_note)),
                    ),
                    title: Text(track.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(track.artist, style: const TextStyle(color: Colors.white54), maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      icon: const Icon(Icons.play_circle_fill, color: Colors.blueAccent, size: 36),
                      onPressed: () => widget.onPlay(track),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// --- ЗАГЛУШКИ ---
class HomeScreen extends StatelessWidget {
  final Function(Track) onPlay;
  const HomeScreen({super.key, required this.onPlay});
  @override
  Widget build(BuildContext context) {
    return const SafeArea(bottom: false, child: Center(child: Text('Главная (в разработке)', style: TextStyle(color: Colors.white54))));
  }
}

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return const SafeArea(bottom: false, child: Center(child: Text('Обзор (в разработке)', style: TextStyle(color: Colors.white54))));
  }
}

class LibraryScreen extends StatelessWidget {
  final Function(Track) onPlay;
  const LibraryScreen({super.key, required this.onPlay});
  @override
  Widget build(BuildContext context) {
    return const SafeArea(bottom: false, child: Center(child: Text('Библиотека (в разработке)', style: TextStyle(color: Colors.white54))));
  }
}

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return const SafeArea(bottom: false, child: Center(child: Text('Избранное (в разработке)', style: TextStyle(color: Colors.white54))));
  }
}

// --- ПОЛНОЭКРАННЫЙ ПЛЕЕР ---
class PlayerScreen extends StatefulWidget {
  final Track track;
  final AudioPlayer player;
  const PlayerScreen({super.key, required this.track, required this.player});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          widget.track.thumbnail.isNotEmpty 
              ? Image.network(widget.track.thumbnail, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Colors.black))
              : Container(color: Colors.black),
          BackdropFilter(filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30), child: Container(color: Colors.black.withOpacity(0.6))),
          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topLeft,
                  child: IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 40, color: Colors.white), onPressed: () => Navigator.pop(context)),
                ),
                const Spacer(),
                Container(
                  width: 280, height: 280,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 30, offset: const Offset(0, 10))],
                    image: widget.track.thumbnail.isNotEmpty ? DecorationImage(image: NetworkImage(widget.track.thumbnail), fit: BoxFit.cover) : null,
                  ),
                  child: widget.track.thumbnail.isEmpty ? const Icon(Icons.music_note, size: 100, color: Colors.white30) : null,
                ),
                const SizedBox(height: 40),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(widget.track.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(height: 8),
                Text(widget.track.artist, style: const TextStyle(fontSize: 16, color: Colors.white70)),
                const SizedBox(height: 30),
                StreamBuilder<Duration>(
                  stream: widget.player.positionStream,
                  builder: (context, snapshot) {
                    final position = snapshot.data ?? Duration.zero;
                    final duration = widget.track.duration;
                    final max = duration.inMilliseconds.toDouble();
                    final double value = position.inMilliseconds.toDouble().clamp(0.0, max > 0 ? max : 1.0).toDouble();
                    return Column(
                      children: [
                        Slider(value: value, max: max == 0 ? 1.0 : max, activeColor: Colors.white, inactiveColor: Colors.white24, onChanged: (v) => widget.player.seek(Duration(milliseconds: v.toInt()))),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_format(position), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                              Text(_format(duration), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton(icon: const Icon(Icons.skip_previous_rounded, size: 45, color: Colors.white), onPressed: () {}),
                    StreamBuilder<PlayerState>(
                      stream: widget.player.playerStateStream,
                      builder: (context, snapshot) {
                        final playing = snapshot.data?.playing ?? false;
                        return Container(
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: IconButton(
                            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 45, color: Colors.black),
                            onPressed: () => playing ? widget.player.pause() : widget.player.play(),
                          ),
                        );
                      },
                    ),
                    IconButton(icon: const Icon(Icons.skip_next_rounded, size: 45, color: Colors.white), onPressed: () {}),
                  ],
                ),
                const SizedBox(height: 50),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _format(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
