import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../models/media_item.dart';
import '../services/my_list_service.dart';
import '../widgets/shimmer_loading.dart';
import 'movie_details_screen.dart';

class MyListScreen extends StatefulWidget {
  const MyListScreen({super.key});

  @override
  State<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends State<MyListScreen> {
  final MyListService _myListService = MyListService();
  List<MediaItem> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadList();
  }

  Future<void> _loadList() async {
    final items = await _myListService.getMyList();
    if (!mounted) return;
    setState(() {
      _items = items;
      _isLoading = false;
    });
  }

  Future<void> _removeItem(MediaItem item) async {
    await _myListService.removeFromList(item.id, isMovie: item.isMovie);
    _loadList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My List'),
        centerTitle: true,
        backgroundColor: AppTheme.backgroundMain,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const PosterGridShimmer(
              crossAxisCount: 3,
              childAspectRatio: 0.65,
            )
          : _items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bookmark_outline,
                        size: 64,
                        color: AppTheme.textSecondary.withValues(alpha: 0.4),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Your list is empty',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add movies and TV shows to your list\nto watch later.',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    return _buildListItem(_items[index]);
                  },
                ),
    );
  }

  Widget _buildListItem(MediaItem item) {
    final year = item.releaseDate.length >= 4
        ? item.releaseDate.substring(0, 4)
        : '';
    final type = item.isMovie ? 'Movie' : 'TV Show';

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailsScreen(item: item),
          ),
        ).then((_) => _loadList());
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Poster
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: item.posterPath != null
                  ? Image.network(
                      '${ApiConstants.tmdbImageBaseUrl}${item.posterPath}',
                      width: 100,
                      height: 140,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 100,
                        height: 140,
                        color: AppTheme.backgroundSecondary,
                        child: const Icon(Icons.movie,
                            color: AppTheme.textSecondary),
                      ),
                    )
                  : Container(
                      width: 100,
                      height: 140,
                      color: AppTheme.backgroundSecondary,
                      child: const Icon(Icons.movie,
                          color: AppTheme.textSecondary, size: 40),
                    ),
            ),

            const SizedBox(width: 14),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  // Title + Year
                  Text(
                    year.isNotEmpty ? '${item.title} ($year)' : item.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 8),

                  // Tags
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (year.isNotEmpty) _buildTag(year),
                      _buildTag(type),
                      _buildTag('EN'),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Rating
                  Row(
                    children: [
                      Text(
                        item.voteAverage.toStringAsFixed(1),
                        style: const TextStyle(
                          color: AppTheme.textHighlight,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.star_rounded,
                        color: AppTheme.textHighlight,
                        size: 18,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Remove button
            IconButton(
              icon: const Icon(
                Icons.bookmark_remove_outlined,
                color: AppTheme.primaryAccent,
              ),
              onPressed: () => _removeItem(item),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.textSecondary.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 11,
        ),
      ),
    );
  }
}
