import 'package:sembast_web/sembast_web.dart';

Future<Database> openAccountDatabase() =>
    databaseFactoryWeb.openDatabase('pa_account_learning_v1');
