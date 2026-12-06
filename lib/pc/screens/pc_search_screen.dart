import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../models/media_item.dart';
import '../../services/tmdb_service.dart';
import '../../widgets/shimmer_loading.dart';
import '../widgets/pc_media_card.dart';

class PcSearchScreen extends StatefulWidget {
  const PcSearchScreen({super.key});

  @override
  State<PcSearchScreen> createState() => _PcSearchScreenState();
}

class _PcSearchScreenState extends State<PcSearchScreen> {
  final TmdbService _tmdbService = TmdbService();
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;

  List<MediaItem> _searchResults = [];
  List<MediaItem> _trendingItems = [];
  bool _isLoading = false;
  bool _isLoadingTrending = true;
  String _query = '';
  int _selectedCategory = 0;

  static const List<String> _categories = [
    'Movies',
    'TV Series',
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
        case 0:
          results = await _tmdbService.getPopular(isMovie: true);
          break;
        case 1:
          results = await _tmdbService.getPopular(isMovie: false);
          break;
        case 2:
          results = await _tmdbService.getByGenre(99, isMovie: true);
          break;
        case 3:
          results = await _tmdbService.getByGenre(10770, isMovie: true);
          break;
        default:
          results = await _tmdbService.getPopular(isMovie: true);
      }
      if (!mounted || category != _selectedCategory) return;
      setState(() {
        _trendingItems =
            results.where((item) => item.posterPath != null).toList();
        _isLoadingTrending = false;
      });
    } catch (e) {
      debugPrint('PC Search trending error: $e');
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

    setState(() => _isLoading = true);
    _debounce = Timer(
      const Duration(milliseconds: 350),
      () => _performSearch(query.trim()),
    );
  }

  Future<void> _performSearch(String query) async {
    try {
      final results = await _tmdbService.search(query);
      if (!mounted || query != _query.trim()) return;
      setState(() {
        _searchResults = results;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('PC Search error: $e');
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
    final displayItems = _query.trim().isNotEmpty ? _searchResults : _trendingItems;
    final busy = _query.trim().isNotEmpty ? _isLoading : _isLoadingTrending;

    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Search Bar inline
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Search',
                style: Theme.of(context)
                    .textTheme
                    .displaySmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 28),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(left: 16, right: 10),
                          child: Icon(
                            Icons.search_rounded,
                            color: AppTheme.textSecondary,
                            size: 22,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: _onSearchChanged,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Search movies, TV shows, documentaries...',
                              hintStyle: TextStyle(
                                color: AppTheme.textSecondary
                                    .withValues(alpha: 0.6),
                                fontSize: 14,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ),
                        if (_query.isNotEmpty)
                          IconButton(
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.textSecondary,
                              size: 19,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Category pills + result count
          Row(
            children: [
              if (_query.trim().isEmpty)
                Wrap(
                  spacing: 10,
                  children: List.generate(_categories.length, (index) {
                    final selected = _selectedCategory == index;
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => _onCategoryChanged(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.primaryAccent
                                : AppTheme.backgroundSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.primaryAccent
                                  : Colors.white.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Text(
                            _categories[index],
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                )
              else
                Text(
                  'Results for "${_query.trim()}"',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              const Spacer(),
              if (!busy)
                Text(
                  '${displayItems.length} titles',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),

          const SizedBox(height: 22),

          // Multi-column desktop grid
          Expanded(
            child: busy
                ? const PosterGridShimmer(
                    maxCrossAxisExtent: 205,
                    childAspectRatio: 0.62,
                    crossAxisSpacing: 20,
                    mainAxisSpacing: 24,
                    padding: EdgeInsets.only(bottom: 36),
                    showLabels: true,
                  )
                : displayItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 64,
                              color:
                                  AppTheme.textSecondary.withValues(alpha: 0.4),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'No results found',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Try another title or browse popular categories.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.only(bottom: 36),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 205,
                          childAspectRatio: 0.54,
                          crossAxisSpacing: 20,
                          mainAxisSpacing: 24,
                        ),
                        itemCount: displayItems.length,
                        itemBuilder: (context, index) {
                          return PcMediaCard(
                            item: displayItems[index],
                            showTypeBadge: _query.trim().isNotEmpty,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
