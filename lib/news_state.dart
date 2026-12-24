import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'news_article.dart';
import 'news_api_client.dart';

enum _Loading { idle, foreground, more }

class NewsState extends ChangeNotifier {
  final NewsApiClient client = NewsApiClient();

  List<NewsArticle> articles = [];

  Map<String, NewsArticle> favorites = {};

  _Loading _loading = _Loading.idle;

  bool get isLoading => _loading == _Loading.foreground;
  bool get isLoadingMore => _loading == _Loading.more;
  bool hasMore = true;

  String? errorMessage;

  String category = 'general';
  String query = '';

  int page = 1;
  int _feedGeneration = 0;

  NewsState() {
    loadFavorites();
  }

  List<NewsArticle> get favoriteArticles => favorites.values.toList();

  bool isFavorite(NewsArticle article) {
    return favorites.containsKey(article.url);
  }

  Future<void> loadNews({bool refresh = false}) async {
    if (_loading != _Loading.idle) {
      return;
    }

    if (refresh) {
      page = 1;
      hasMore = true;
    }

    await _loadPage(_Loading.foreground);
  }

  Future<void> loadMore() async {
    if (_loading != _Loading.idle || !hasMore) {
      return;
    }

    await _loadPage(_Loading.more);
  }

  Future<void> _loadPage(_Loading mode) async {
    final generation = _feedGeneration;

    final topic = category;
    final search = query;
    final pageToLoad = page;
    _loading = mode;
    errorMessage = null;
    notifyListeners();

    List<NewsArticle>? result;
    String? error;
    try {
      result = await client.getNews(
        category: topic,
        query: search,
        page: pageToLoad,
      );
    } catch (e) {
      error = e.toString();
    }

    if (generation != _feedGeneration) return;
    if (result != null) {
      _applyPage(
        result,
        replaceArticles: mode == _Loading.foreground && pageToLoad == 1,
      );
    }
    errorMessage = error;
    _loading = _Loading.idle;
    notifyListeners();
  }

  void _applyPage(List<NewsArticle> result, {required bool replaceArticles}) {
    if (replaceArticles) {
      articles = result;
    } else {
      final seen = articles.map((article) => article.url).toSet();
      for (final article in result) {
        if (seen.add(article.url)) {
          articles.add(article);
        }
      }
    }

    hasMore = result.length == NewsApiClient.pageSize;

    if (result.isNotEmpty) {
      page++;
    }
  }

  Future<void> changeCategory(String newCategory) async {
    category = newCategory;
    query = '';

    await _reloadForNewFilter();
  }

  Future<void> searchNews(String newQuery) async {
    query = newQuery.trim();

    await _reloadForNewFilter();
  }

  Future<void> _reloadForNewFilter() {
    _feedGeneration++;
    articles = [];
    _loading = _Loading.idle;
    return loadNews(refresh: true);
  }

  @override
  void dispose() {
    _feedGeneration++;
    super.dispose();
  }

  Future<void> toggleFavorite(NewsArticle article) async {
    if (favorites.remove(article.url) == null) {
      favorites[article.url] = article;
    }

    final prefs = await SharedPreferences.getInstance();

    final savedArticles = [
      for (final article in favorites.values) article.toJson(),
    ];

    await prefs.setString('favorite_articles', jsonEncode(savedArticles));

    notifyListeners();
  }

  Future<void> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();

    final savedData = prefs.getString('favorite_articles');

    if (savedData == null) {
      return;
    }

    final List savedArticles = jsonDecode(savedData);

    for (final item in savedArticles) {
      final article = NewsArticle.fromJson(item);

      favorites[article.url] = article;
    }

    notifyListeners();
  }
}
