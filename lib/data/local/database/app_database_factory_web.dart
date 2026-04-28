import 'package:sembast_web/sembast_web.dart';

Future<Database> openAppDatabase(String name) {
  return databaseFactoryWeb.openDatabase(name);
}
