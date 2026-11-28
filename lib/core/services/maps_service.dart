import 'package:url_launcher/url_launcher.dart';

class MapsService {
  static Future<bool> openNearbyStations() {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': 'EV charging stations near me',
    });
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openDirections({
    required String stationName,
    required String city,
  }) {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$stationName, $city, Saudi Arabia',
      'travelmode': 'driving',
    });
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openOperator(String url) {
    return launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  }

  static Future<bool> openSource(String url) {
    return launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  }
}