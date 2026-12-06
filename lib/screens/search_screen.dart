import 'dart:async';
import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/tmdb_service.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../widgets/shimmer_loading.dart';
import 'movie_details_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TmdbService _tmdbService = TmdbService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  List<MediaItem> _searchResults = [];
  List<MediaItem> _trendingItems = [];
  bool _isLoading = false;
  bool _isLoadingTrending = true;
  String _query = '';
  int _selectedCategory = 0;

  final List<String> _categories = [
    'Movies',
    'Tv Series',
    'Documentary',
    'Sports',
  ];

  @override
  void initState() {
    super.initState();
    _loadTrending();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTrending() async {
    final category = _selectedCategory;
    try {
      List<MediaItem> results;
      switch (_selectedCategory) {
        case 0: // Movies
          results = await _tmdbService.getPopular(isMovie: true);
          break;
        case 1: // TV Series
          results = await _tmdbService.getPopular(isMovie: false);
          break;
        case 2: // Documentary
          results = await _tmdbService.getByGenre(99, isMovie: true);
          break;
        case 3: // Sports
          results = await _tmdbService.getByGenre(10770, isMovie: true);
          break;
        default:
          results = await _tmdbService.getPopular(isMovie: true);
      }
      // Ignore if the user switched tabs while this was loading.
      if (!mounted || category != _selectedCategory) return;
      setState(() {
        _trendingItems = results
            .where((item) => item.posterPath != null)
            .toList();
        _isLoadingTrending = false;
      });
    } catch (e) {
      debugPrint('Error loading trending: $e');
      if (mounted && category == _selectedCategory) {
        setState(() => _isLoadingTrending = false);
      }
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    setState(() => _query = query);

    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isLoading = false;
      });
      return;
    }
    // Wait for a pause in typing instead of searching on every key.
    setState(() => _isLoading = true);
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _performSearch(query.trim()),
    );
  }

  Future<void> _performSearch(String query) async {
    try {
      final results = await _tmdbService.search(query);
      // A newer search may have started while this one was in flight.
      if (!mounted || query != _query.trim()) return;
      setState(() {
        _searchResults = results;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Search error: $e');
      if (mounted && query == _query.trim()) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onCategoryChanged(int index) {
    setState(() {
      _selectedCategory = index;
      _isLoadingTrending = true;
    });
    _loadTrending();
  }

  @override
  Widget build(BuildContext context) {
    final displayItems = _query.isNotEmpty ? _searchResults : _trendingItems;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header text
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Text(
                'Find Movies, Tv series,\nand more..',
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  height: 1.2,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Search bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.backgroundSecondary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(left: 14, right: 10),
                      child: Icon(
                        Icons.search,
                        color: AppTheme.textSecondary,
                        size: 22,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Sherlock Holmes',
                          hintStyle: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: AppTheme.textSecondary.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    if (_query.isNotEmpty)
                      GestureDetector(
                        onTap: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                        child: const Padding(
                          padding: EdgeInsets.only(right: 12),
                          child: Icon(
                            Icons.close,
                            color: AppTheme.textSecondary,
                            size: 20,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Category tabs
            SizedBox(
              height: 36,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: _categories.length,
                itemBuilder: (context, index) {
                  final isSelected = _selectedCategory == index;
                  return GestureDetector(
                    onTap: () => _onCategoryChanged(index),
                    child: Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.primaryAccent
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: isSelected
                            ? null
                            : Border.all(
                                color: AppTheme.textSecondary.withValues(
                                  alpha: 0.2,
                                ),
                              ),
                      ),
                      child: Text(
                        _categories[index],
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppTheme.textSecondary,
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // Results grid
            Expanded(
              child: _isLoading || _isLoadingTrending
                  ? const PosterGridShimmer(
                      crossAxisCount: 3,
                      childAspectRatio: 0.62,
                      padding: EdgeInsets.symmetric(horizontal: 16),
                    )
                  : displayItems.isEmpty && _query.isNotEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.search_off,
                            color: AppTheme.textSecondary.withValues(
                              alpha: 0.4,
                            ),
                            size: 56,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No results found',
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.75,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 16,
                          ),
                      itemCount: displayItems.length,
                      itemBuilder: (context, index) {
                        final item = displayItems[index];
                        return _buildGridCard(item);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridCard(MediaItem item) {
    final year = item.releaseDate.length >= 4
        ? item.releaseDate.substring(0, 4)
        : '';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailsScreen(item: item),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: AppTheme.backgroundSecondary,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Poster
            item.posterPath != null
                ? Image.network(
                    '${ApiConstants.tmdbImageBaseUrl}${item.posterPath}',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: AppTheme.backgroundSecondary,
                      child: const Icon(
                        Icons.movie,
                        color: AppTheme.textSecondary,
                        size: 40,
                      ),
                    ),
                  )
                : const Center(
                    child: Icon(
                      Icons.movie,
                      color: AppTheme.textSecondary,
                      size: 40,
                    ),
                  ),

            // Bottom gradient + title
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 24, 10, 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.85),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Text(
                  year.isNotEmpty ? '${item.title} ($year)' : item.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
