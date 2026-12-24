import 'dart:convert';
import 'package:http/http.dart' as http;
import 'news_article.dart';

class NewsApiClient {
  static const int pageSize = 10;
  static const apiKey = String.fromEnvironment('GNEWS_API_KEY');

  Future<List<NewsArticle>> getNews({
    required String category,
    required String query,
    required int page,
  }) async {
    if (apiKey.isEmpty) {
      throw Exception('Необходимо указать API ключ');
    }

    String endpoint;

    Map<String, String> parameters = {
      'lang': 'ru',
      'country': 'ru',
      'max': pageSize.toString(),
      'page': page.toString(),
      'apikey': apiKey,
    };

    if (query.isNotEmpty) {
      endpoint = '/api/v4/search';
      parameters['q'] = query;
    } else {
      endpoint = '/api/v4/top-headlines';
      parameters['category'] = category;
    }

    final uri = Uri.https(
      'gnews.io',
      endpoint,
      parameters,
    );

    final response = await http.get(uri).timeout(
      const Duration(seconds: 15),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'Ошибка загрузки: ${response.statusCode}',
      );
    }

    final data = jsonDecode(
      utf8.decode(response.bodyBytes),
    );

    final List articles = data['articles'];

    return articles.map((article) {
      return NewsArticle.fromJson(article);
    }).toList();
  }
}
