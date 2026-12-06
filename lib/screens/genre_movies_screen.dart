import 'package:flutter/material.dart';

import '../models/genre.dart';
import '../models/media_item.dart';
import '../services/tmdb_service.dart';
import '../widgets/poster_image.dart';
import '../widgets/shimmer_loading.dart';
import 'movie_details_screen.dart';

class GenreMoviesScreen extends StatefulWidget {
  final Genre genre;
  final bool isMovie;

  const GenreMoviesScreen({
    required this.genre,
    this.isMovie = true,
    super.key,
  });

  @override
  State<GenreMoviesScreen> createState() => _GenreMoviesScreenState();
}

class _GenreMoviesScreenState extends State<GenreMoviesScreen> {
  final TmdbService _tmdbService = TmdbService();
  List<MediaItem> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchGenreItems();
  }

  Future<void> _fetchGenreItems() async {
    try {
      final items = await _tmdbService.getByGenre(
        widget.genre.id,
        isMovie: widget.isMovie,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching genre items: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          widget.genre.name,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.black,
        iconTheme: IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const PosterGridShimmer(
              crossAxisCount: 3,
              childAspectRatio: 0.65,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            )
          : GridView.builder(
              padding: EdgeInsets.all(16.0),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.65,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => MovieDetailsScreen(item: item),
                      ),
                    );
                  },
                  // AssetImage can't draw the old .svg fallback, so use
                  // the shared poster widget instead.
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: PosterImage(item.posterPath),
                  ),
                );
              },
            ),
    );
  }
}
