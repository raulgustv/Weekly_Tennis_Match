import 'package:url_launcher/url_launcher.dart';
import 'api.dart';

enum MtcLink { auth, help, profile, rankingRules, ranking, admin, terms }
const _links = {
  MtcLink.auth: 'https://madridtenniscommunity.es/auth',
  MtcLink.help: 'https://madridtenniscommunity.es/help',
  MtcLink.profile: 'https://madridtenniscommunity.es/profile',
  MtcLink.rankingRules: 'https://res.cloudinary.com/rgustv-personal/image/upload/v1796731681/Ranking%20rules/vtfkfdvmo3lmo5z3ojso.pdf',
  MtcLink.ranking: 'https://madridtenniscommunity.es/ranking',
  MtcLink.admin: 'https://madridtenniscommunity.es/admin/dashboard',
  MtcLink.terms: 'https://madridtenniscommunity.es/terms-and-conditions',
};
Future<void> openMtcLink(MtcLink link) async {
  if (HttpsTransport.configuredForLocalTest) {
    throw const ApiFailure('Website links are disabled in local test mode.');
  }
  try {
    if (!await launchUrl(Uri.parse(_links[link]!), mode: LaunchMode.externalApplication)) {
      throw const ApiFailure('Unable to open the website.');
    }
  } catch (_) {
    throw const ApiFailure('Unable to open the website.');
  }
}
