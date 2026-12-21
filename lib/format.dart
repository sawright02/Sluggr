import 'package:intl/intl.dart';

final _usd = NumberFormat.currency(locale: 'en_US', symbol: r'$');
final _date = DateFormat.yMMMd('en_US');

String formatCents(int cents) => _usd.format(cents / 100);

String formatDate(DateTime date) => _date.format(date);

String cardCountLabel(int count) => count == 1 ? '1 card' : '$count cards';
