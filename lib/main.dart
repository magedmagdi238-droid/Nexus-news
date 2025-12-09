import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
// تم إزالة import 'package:flutter/services.dart'; لأنه غير مستخدم
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';

// -----------------------------------------------------------------------------
// CONFIGURATION & CONSTANTS
// -----------------------------------------------------------------------------
const String kApiKey = 'c217ce0ed48147ada60b989b47e36a38';
const Color kPrimaryColor = Color(0xFF0F172A); // Slate 900
const Color kAccentColor = Color(0xFFEA580C); // Orange 600
const Color kBackgroundColor = Color(0xFFF8FAFC); // Slate 50
const String kAppName = 'NEXUS';

// -----------------------------------------------------------------------------
// MAIN ENTRY POINT
// -----------------------------------------------------------------------------
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Local Notifications
  await NotificationService.init();

  runApp(const NexusApp());
}

class NexusApp extends StatelessWidget {
  const NexusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kBackgroundColor,
        colorScheme: ColorScheme.fromSeed(
          seedColor: kPrimaryColor,
          primary: kPrimaryColor,
          secondary: kAccentColor,
          surface: Colors.white,
        ),
        textTheme: TextTheme(
          displayLarge: GoogleFonts.playfairDisplay(
              fontWeight: FontWeight.w900, color: kPrimaryColor),
          displayMedium: GoogleFonts.playfairDisplay(
              fontWeight: FontWeight.bold, color: kPrimaryColor),
          headlineSmall: GoogleFonts.playfairDisplay(
              fontWeight: FontWeight.bold, color: kPrimaryColor),
          bodyLarge: GoogleFonts.merriweather(
              height: 1.6, color: const Color(0xFF334155)), // Slate 700
          bodyMedium:
              GoogleFonts.inter(color: const Color(0xFF475569)), // Slate 600
          labelSmall: GoogleFonts.inter(
              fontWeight: FontWeight.bold, letterSpacing: 1.2),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: kPrimaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

// -----------------------------------------------------------------------------
// SERVICES
// -----------------------------------------------------------------------------

/// Handles API Calls
class NewsService {
  static const String _baseUrl = 'https://api.worldnewsapi.com';

  static Future<List<Article>> fetchTopNews(String country) async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final url = Uri.parse(
        '$_baseUrl/top-news?source-country=$country&language=en&date=$today');

    try {
      final response = await http.get(url, headers: {'x-api-key': kApiKey});
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List<Article> articles = [];
        if (data['top_news'] != null) {
          for (var item in data['top_news']) {
            if (item['news'] != null) {
              articles.addAll((item['news'] as List)
                  .map((e) => Article.fromJson(e))
                  .toList());
            }
          }
        }
        // Filter articles without images for better UI
        return articles
            .where((a) => a.image != null && a.image!.isNotEmpty)
            .take(15)
            .toList();
      } else {
        throw Exception('Failed to load news');
      }
    } catch (e) {
      throw Exception('Connection Error: $e');
    }
  }

  static Future<List<Article>> searchNews(String query) async {
    final date = DateFormat('yyyy-MM-dd')
        .format(DateTime.now().subtract(const Duration(days: 30)));
    final url = Uri.parse(
        '$_baseUrl/search-news?text=${Uri.encodeComponent(query)}&language=en&earliest-publish-date=$date');

    try {
      final response = await http.get(url, headers: {'x-api-key': kApiKey});
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['news'] != null) {
          final List articles = data['news'];
          return articles
              .map((e) => Article.fromJson(e))
              .where((a) => a.image != null && a.image!.isNotEmpty)
              .take(15)
              .toList();
        }
        return [];
      } else {
        throw Exception('Search failed');
      }
    } catch (e) {
      throw Exception(e.toString());
    }
  }
}

/// Handles Local Notifications
class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings settings =
        InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(settings);

    // Create channel for Android
    if (Platform.isAndroid) {
      // تم التعديل هنا: استخدام const بدلاً من final
      const AndroidNotificationChannel channel = AndroidNotificationChannel(
        'nexus_news_channel', // id
        'Nexus News Alerts', // title
        description: 'Important headlines and alerts',
        importance: Importance.max,
      );

      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
    }
  }

  static Future<void> showNotification(
      {required String title, required String body}) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      'nexus_news_channel',
      'Nexus News Alerts',
      channelDescription: 'Important headlines and alerts',
      importance: Importance.max,
      priority: Priority.high,
      color: kAccentColor,
    );
    const NotificationDetails details =
        NotificationDetails(android: androidDetails);
    await _notificationsPlugin.show(0, title, body, details);
  }
}

// -----------------------------------------------------------------------------
// MODELS
// -----------------------------------------------------------------------------
class Article {
  final int id;
  final String title;
  final String? text;
  final String? summary;
  final String? url;
  final String? image;
  final String publishDate;
  final String? author;
  final String? sourceCountry;

  Article({
    required this.id,
    required this.title,
    this.text,
    this.summary,
    this.url,
    this.image,
    required this.publishDate,
    this.author,
    this.sourceCountry,
  });

  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      id: json['id'] ?? 0,
      title: json['title'] ?? 'No Title',
      text: json['text'],
      summary: json['summary'],
      url: json['url'],
      image: json['image'],
      publishDate: json['publish_date'] ?? DateTime.now().toIso8601String(),
      author: json['author'],
      sourceCountry: json['source_country'],
    );
  }
}

// -----------------------------------------------------------------------------
// UI SCREENS & WIDGETS
// -----------------------------------------------------------------------------

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  String _selectedCategory = 'us';
  List<Article> _articles = [];
  bool _isLoading = true;
  String _pageTitle = 'Top Headlines';
  bool _isLive = true;

  final Map<String, String> _categories = {
    'HEADLINES': 'us',
    'UK': 'gb',
    'M.EAST': 'ae',
    'ASIA': 'jp',
    'EUROPE': 'de',
  };

  @override
  void initState() {
    super.initState();
    _loadNews();
  }

  Future<void> _loadNews() async {
    setState(() => _isLoading = true);
    try {
      final articles = await NewsService.fetchTopNews(_selectedCategory);
      setState(() {
        _articles = articles;
        _isLoading = false;
      });

      // Simulate a notification for "Breaking News" occasionally
      if (articles.isNotEmpty && DateTime.now().second % 10 == 0) {
        NotificationService.showNotification(
          title: "BREAKING NEWS",
          body: articles[0].title,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text("Connection Error: unable to retrieve intelligence.")),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  void _onCategorySelected(String key, String value) {
    setState(() {
      _selectedCategory = value;
      _pageTitle = key == 'HEADLINES' ? 'Top Headlines' : 'Headlines: $key';
      _isLive = true;
    });
    _loadNews();
  }

  void _openSearch() {
    Navigator.of(context).push(PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) =>
          const SearchScreen(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, -1.0); // Slide down
        const end = Offset.zero;
        const curve = Curves.easeOut;
        var tween =
            Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
        return SlideTransition(position: animation.drive(tween), child: child);
      },
    ));
  }

  void _openReader(Article article) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ArticleReaderSheet(article: article),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Header
          SliverAppBar(
            pinned: true,
            floating: true,
            expandedHeight: 110.0,
            title: Row(
              children: [
                Container(
                  width: 35,
                  height: 35,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFF97316),
                        Color(0xFFC2410C)
                      ], // Orange 500-700
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(color: Colors.black26, blurRadius: 4)
                    ],
                  ),
                  child: Center(
                    child: Text('N',
                        style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.bold, fontSize: 20)),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('NEXUS',
                        style: GoogleFonts.playfairDisplay(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            fontSize: 20)),
                    Text('GLOBAL INTELLIGENCE',
                        style: GoogleFonts.inter(
                            fontSize: 9, color: Colors.grey, letterSpacing: 2)),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.share, color: Colors.white70),
                tooltip: 'Share App',
                onPressed: () {
                  Share.share(
                      'Check out NEXUS - Global Intelligence News App!');
                },
              ),
              GestureDetector(
                onTap: _openSearch,
                child: Container(
                  margin: const EdgeInsets.only(right: 16),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search, size: 16, color: Colors.grey),
                      const SizedBox(width: 8),
                      Text('Search...',
                          style: GoogleFonts.inter(
                              fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(50),
              child: Container(
                color: kPrimaryColor.withValues(alpha: 0.95),
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final key = _categories.keys.elementAt(index);
                    final value = _categories.values.elementAt(index);
                    final isSelected = _selectedCategory == value;
                    return GestureDetector(
                      onTap: () => _onCategorySelected(key, value),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                              bottom: BorderSide(
                            color:
                                isSelected ? kAccentColor : Colors.transparent,
                            width: 3,
                          )),
                        ),
                        child: Text(
                          key,
                          style: GoogleFonts.inter(
                            color: isSelected ? Colors.white : Colors.grey,
                            fontWeight: FontWeight.w600,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          // Title & Live Indicator
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              child: Row(
                children: [
                  Container(
                      width: 6,
                      height: 32,
                      decoration: BoxDecoration(
                          color: kAccentColor,
                          borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(_pageTitle,
                        style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  if (_isLive) ...[
                    // Pulse animation simulated
                    const Icon(Icons.circle, color: Colors.red, size: 12),
                    const SizedBox(width: 6),
                    Text('LIVE FEED',
                        style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                            letterSpacing: 1.5)),
                  ],
                ],
              ),
            ),
          ),

          // Content
          if (_isLoading)
            SliverFillRemaining(child: _buildSkeletonLoader())
          else if (_articles.isEmpty)
            SliverFillRemaining(
                child: Center(
                    child: Text("No intelligence data found.",
                        style: GoogleFonts.playfairDisplay(
                            fontSize: 18, color: Colors.grey))))
          else
            SliverList(
              delegate: SliverChildListDelegate([
                // Hero Section (First Article)
                if (_articles.isNotEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: HeroArticleCard(
                        article: _articles[0],
                        onTap: () => _openReader(_articles[0])),
                  ),

                // Featured Grid (Next 2 articles)
                if (_articles.length > 2)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                            child: SideArticleCard(
                                article: _articles[1],
                                onTap: () => _openReader(_articles[1]))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: SideArticleCard(
                                article: _articles[2],
                                onTap: () => _openReader(_articles[2]))),
                      ],
                    ),
                  ),

                // Divider
                Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(),
                      const SizedBox(height: 16),
                      Text("LATEST DISPATCHES",
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: Colors.grey)),
                    ],
                  ),
                ),

                // List View (Remaining)
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _articles.length - 3,
                  itemBuilder: (context, index) {
                    final article = _articles[index + 3];
                    return StandardArticleCard(
                        article: article, onTap: () => _openReader(article));
                  },
                ),

                const SizedBox(height: 50),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Container(height: 250, color: Colors.white),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: Container(height: 150, color: Colors.white)),
              const SizedBox(width: 16),
              Expanded(child: Container(height: 150, color: Colors.white)),
            ]),
            const SizedBox(height: 16),
            Expanded(child: Container(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// SEARCH SCREEN
// -----------------------------------------------------------------------------

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  List<String> _history = [];
  List<Article> _results = [];
  bool _searching = false;
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history = prefs.getStringList('nexus_history') ?? [];
    });
  }

  Future<void> _addToHistory(String term) async {
    if (term.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history.remove(term);
      _history.insert(0, term);
      if (_history.length > 5) _history.removeLast();
    });
    prefs.setStringList('nexus_history', _history);
  }

  void _clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.remove('nexus_history');
    setState(() {
      _history.clear();
    });
  }

  void _performSearch(String query) async {
    if (query.trim().isEmpty) return;
    _addToHistory(query);
    setState(() {
      _searching = true;
      _hasSearched = true;
      _controller.text = query;
    });
    FocusManager.instance.primaryFocus?.unfocus();

    try {
      final results = await NewsService.searchNews(query);
      setState(() {
        _results = results;
        _searching = false;
      });
    } catch (e) {
      setState(() => _searching = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Search failed.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: kPrimaryColor,
        elevation: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'What are you looking for?',
            border: InputBorder.none,
            hintStyle: GoogleFonts.inter(color: Colors.grey),
          ),
          style: GoogleFonts.inter(fontSize: 18, color: kPrimaryColor),
          onSubmitted: _performSearch,
          textInputAction: TextInputAction.search,
        ),
        actions: [
          IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close)),
        ],
      ),
      body: _searching
          ? const Center(child: CircularProgressIndicator(color: kAccentColor))
          : _hasSearched
              ? _buildResults()
              : _buildSuggestions(),
    );
  }

  Widget _buildSuggestions() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TRENDING NOW',
              style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildTag('🤖 AI Revolution'),
              _buildTag('💰 Crypto Market'),
              _buildTag('🚀 SpaceX'),
              _buildTag('🌍 Climate Change'),
              _buildTag('⚽ Sports'),
            ],
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('RECENT SEARCHES',
                  style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey)),
              if (_history.isNotEmpty)
                TextButton(
                  onPressed: _clearHistory,
                  child: Text('Clear',
                      style:
                          GoogleFonts.inter(fontSize: 10, color: Colors.red)),
                )
            ],
          ),
          ListView.builder(
            shrinkWrap: true,
            itemCount: _history.length,
            itemBuilder: (context, index) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    const Icon(Icons.history, size: 18, color: Colors.grey),
                title: Text(_history[index],
                    style: GoogleFonts.inter(color: Colors.black87)),
                trailing:
                    const Icon(Icons.north_west, size: 14, color: Colors.grey),
                onTap: () => _performSearch(_history[index]),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTag(String label) {
    return ActionChip(
      label: Text(label),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: const StadiumBorder(side: BorderSide(color: Colors.grey)),
      labelStyle: GoogleFonts.inter(fontSize: 12, color: Colors.black87),
      onPressed: () => _performSearch(label
          .replaceAll(RegExp(r'[^\w\s]+'), '')
          .trim()), // strip emoji for search
    );
  }

  Widget _buildResults() {
    if (_results.isEmpty) {
      return Center(
          child: Text("No results found.",
              style: GoogleFonts.playfairDisplay(fontSize: 18)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final article = _results[index];
        return StandardArticleCard(
          article: article,
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => ArticleReaderSheet(article: article),
            );
          },
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// READER MODE (MODAL SHEET)
// -----------------------------------------------------------------------------

class ArticleReaderSheet extends StatelessWidget {
  final Article article;

  const ArticleReaderSheet({super.key, required this.article});

  Future<void> _launchUrl() async {
    if (article.url != null) {
      final Uri uri = Uri.parse(article.url!);
      if (!await launchUrl(uri)) {
        throw Exception('Could not launch ${article.url}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(blurRadius: 20, color: Colors.black45)],
      ),
      child: Column(
        children: [
          // Drag Handle & Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.black12)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.orange[100]!)),
                  child: Text('READER VIEW',
                      style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: kAccentColor)),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.share, size: 20),
                      onPressed: () {
                        Share.share(
                            '${article.title}\n\nRead more on NEXUS: ${article.url}');
                      },
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: CircleAvatar(
                        backgroundColor: Colors.grey[100],
                        radius: 16,
                        child: const Icon(Icons.close,
                            size: 18, color: Colors.black54),
                      ),
                    ),
                  ],
                )
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 24),
                  // Metadata
                  Row(
                    children: [
                      Text(
                          DateFormat('MMM dd, yyyy')
                              .format(DateTime.parse(article.publishDate)),
                          style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey)),
                      Container(
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                              color: Colors.grey, shape: BoxShape.circle)),
                      Expanded(
                          child: Text(article.author ?? 'NEXUS STAFF',
                              style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: kPrimaryColor),
                              overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Title
                  Text(article.title,
                      style: Theme.of(context)
                          .textTheme
                          .displayMedium
                          ?.copyWith(height: 1.1)),

                  const SizedBox(height: 24),

                  // Image
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: CachedNetworkImage(
                      imageUrl: article.image ?? '',
                      height: 250,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (context, url) =>
                          Container(color: Colors.grey[200]),
                      errorWidget: (context, url, error) => Container(
                          color: kPrimaryColor,
                          child: const Icon(Icons.broken_image,
                              color: Colors.white)),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Text Content (with Drop Cap Simulation)
                  RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.bodyLarge,
                      children: [
                        if ((article.text ?? article.summary ?? '').isNotEmpty)
                          TextSpan(
                            text: (article.text ?? article.summary ?? '')[0],
                            style: GoogleFonts.playfairDisplay(
                                fontSize: 50,
                                height: 0.8,
                                fontWeight: FontWeight.bold,
                                color: kAccentColor),
                          ),
                        TextSpan(
                          text:
                              (article.text ?? article.summary ?? '').length > 1
                                  ? (article.text ?? article.summary ?? '')
                                      .substring(1)
                                  : '',
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  // Open Original Button
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: kBackgroundColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: Column(
                      children: [
                        Text('Continue reading the full story at the source',
                            style: GoogleFonts.inter(
                                color: Colors.grey[600],
                                fontSize: 12,
                                fontWeight: FontWeight.w500)),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _launchUrl,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: kPrimaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 32, vertical: 16),
                            shape: const StadiumBorder(),
                            elevation: 5,
                          ),
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Open Original Article',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                        )
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// WIDGETS
// -----------------------------------------------------------------------------

class HeroArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;

  const HeroArticleCard(
      {super.key, required this.article, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 400,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 10,
                offset: const Offset(0, 5))
          ],
          image: DecorationImage(
            image: CachedNetworkImageProvider(article.image ?? ''),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(
                Colors.black.withValues(alpha: 0.2), BlendMode.darken),
          ),
        ),
        child: Stack(
          children: [
            // Gradient Overlay
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.transparent,
                    Color(0xE60F172A)
                  ],
                ),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: kAccentColor,
                        borderRadius: BorderRadius.circular(4)),
                    child: Text('TOP STORY',
                        style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                  ),
                  const SizedBox(height: 12),
                  Text(article.title,
                      style: GoogleFonts.playfairDisplay(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1.2),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(article.author ?? 'NEXUS',
                          style: GoogleFonts.inter(
                              fontSize: 12, color: Colors.white70)),
                      const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('•',
                              style: TextStyle(color: Colors.white70))),
                      Text(
                          DateFormat('MMM dd')
                              .format(DateTime.parse(article.publishDate)),
                          style: GoogleFonts.inter(
                              fontSize: 12, color: Colors.white70)),
                    ],
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SideArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;

  const SideArticleCard(
      {super.key, required this.article, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          image: DecorationImage(
            image: CachedNetworkImageProvider(article.image ?? ''),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xCC0F172A)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(article.title,
                    style: GoogleFonts.playfairDisplay(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StandardArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback onTap;

  const StandardArticleCard(
      {super.key, required this.article, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CachedNetworkImage(
                    imageUrl: article.image ?? '',
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        Container(color: Colors.grey[200]),
                    errorWidget: (context, url, error) => Container(
                        color: Colors.grey[300],
                        child: const Icon(Icons.image)),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(4)),
                    child: Text(article.sourceCountry?.toUpperCase() ?? 'INTL',
                        style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.black)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(article.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontFamily: GoogleFonts.playfairDisplay().fontFamily,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
                (article.text ?? article.summary ?? '')
                    .replaceAll(RegExp(r'<[^>]*>'), ''),
                style: Theme.of(context).textTheme.bodyMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                    DateFormat('MMM dd, yyyy')
                        .format(DateTime.parse(article.publishDate)),
                    style: GoogleFonts.inter(fontSize: 11, color: Colors.grey)),
                // تم التعديل هنا: استخدام const
                const Icon(Icons.arrow_forward, size: 16, color: kAccentColor)
              ],
            )
          ],
        ),
      ),
    );
  }
}
