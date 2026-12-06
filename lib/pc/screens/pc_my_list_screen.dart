import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../models/media_item.dart';
import '../../services/my_list_service.dart';
import '../../widgets/shimmer_loading.dart';
import '../widgets/pc_media_card.dart';

class PcMyListScreen extends StatefulWidget {
  final ValueNotifier<int>? activeTabNotifier;
  final int tabIndex;
  final bool embeddedInSidebar;

  const PcMyListScreen({
    super.key,
    this.activeTabNotifier,
    this.tabIndex = 3,
    this.embeddedInSidebar = false,
  });

  @override
  State<PcMyListScreen> createState() => _PcMyListScreenState();
}

class _PcMyListScreenState extends State<PcMyListScreen> {
  final MyListService _myListService = MyListService();
  List<MediaItem> _items = [];
  bool _isLoading = true;
  int _filterIndex = 0; // 0 = All, 1 = Movies, 2 = TV Shows

  @override
  void initState() {
    super.initState();
    widget.activeTabNotifier?.addListener(_onTabChanged);
    MyListService.revisionNotifier.addListener(_loadList);
    _loadList();
  }

  @override
  void dispose() {
    widget.activeTabNotifier?.removeListener(_onTabChanged);
    MyListService.revisionNotifier.removeListener(_loadList);
    super.dispose();
  }

  void _onTabChanged() {
    if (widget.activeTabNotifier?.value == widget.tabIndex) {
      _loadList();
    }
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

  List<MediaItem> get _filteredItems {
    if (_filterIndex == 1) return _items.where((i) => i.isMovie).toList();
    if (_filterIndex == 2) return _items.where((i) => !i.isMovie).toList();
    return _items;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              if (!widget.embeddedInSidebar) ...[
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
              ],
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My List',
                    style: Theme.of(context)
                        .textTheme
                        .displaySmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_items.length} saved title${_items.length == 1 ? '' : 's'}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
              const Spacer(),

              // Filter segmented control
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.backgroundSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Row(
                  children: [
                    _buildFilterPill('All', 0),
                    _buildFilterPill('Movies', 1),
                    _buildFilterPill('TV Shows', 2),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Body
          Expanded(
            child: _isLoading
                ? const PosterGridShimmer(
                    maxCrossAxisExtent: 205,
                    childAspectRatio: 0.62,
                    crossAxisSpacing: 20,
                    mainAxisSpacing: 24,
                    padding: EdgeInsets.only(bottom: 36),
                    showLabels: true,
                  )
                : filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bookmark_outline_rounded,
                              size: 68,
                              color:
                                  AppTheme.textSecondary.withValues(alpha: 0.4),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _items.isEmpty
                                  ? 'Your list is empty'
                                  : 'No matching titles in this filter',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Save movies and TV shows to watch them anytime.',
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
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          return PcMediaCard(
                            item: item,
                            showTypeBadge: true,
                            onReturn: _loadList,
                            onRemove: () => _removeItem(item),
                          );
                        },
                      ),
          ),
        ],
      ),
    );

    if (widget.embeddedInSidebar) return content;
    return Scaffold(
      backgroundColor: AppTheme.backgroundMain,
      body: content,
    );
  }

  Widget _buildFilterPill(String label, int index) {
    final selected = _filterIndex == index;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => setState(() => _filterIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
