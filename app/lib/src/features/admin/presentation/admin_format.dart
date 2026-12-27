import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';




List<String> stringList(dynamic value) =>
    asJsonList(value).map((x) => '$x').toList();

List<double> doubleList(dynamic value) =>
    asJsonList(value).map((x) => asJsonNum(x)).toList();


int integer(dynamic value) => asJsonNum(value).round();

String compact(dynamic value) {
  final n = asJsonNum(value);
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return '${n.round()}';
}

String credits(dynamic value) {
  if (value == null || '$value'.isEmpty) return '—';
  return formatLedgerCredits(asJsonNum(value), exact: true);
}

String money(dynamic credits) {
  if (credits == null || '$credits'.isEmpty) return '\$0.00';
  return formatLedgerUsd(asJsonNum(credits));
}

/// Dollars with cents, or up to four decimals below a cent.
String usd(double v) =>
    v >= .01 || v == 0 ? '\$${v.toStringAsFixed(2)}' : '\$${compactDecimal(v)}';

String perMinute(dynamic units) {
  if (units == null || '$units'.isEmpty || asJsonNum(units) == 0) {
    return appL10n.defaultLabel;
  }
  return '${formatLedgerUsd(asJsonNum(units))}/min';
}

String humanKey(String key) {
  final words = key.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  if (words.isEmpty) return key;
  return words.length <= 4
      ? words.toUpperCase()
      : '${words[0].toUpperCase()}${words.substring(1)}';
}

String modelPrice(dynamic credits) =>
    '\$${compactDecimal(ledgerToUsd(asJsonNum(credits)), decimals: 6)}';

String adminDate(dynamic value) {
  if (value == null || '$value'.isEmpty || value == 0) return '—';
  final date = value is num
      ? DateTime.fromMillisecondsSinceEpoch(value.toInt())
      : DateTime.tryParse('$value');
  if (date == null) return '$value';
  final local = date.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String adminTime(dynamic value) {
  final date = value is num
      ? DateTime.fromMillisecondsSinceEpoch(value.toInt())
      : DateTime.tryParse('$value');
  if (date == null) return '';
  final local = date.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}:${local.second.toString().padLeft(2, '0')}';
}

String bytes(dynamic value) {
  var n = asJsonNum(value);
  if (n <= 0) return '—';
  const units = ['B', 'KiB', 'MiB', 'GiB', 'TiB'];
  var unit = 0;
  while (n >= 1024 && unit < units.length - 1) {
    n /= 1024;
    unit++;
  }
  return '${n.toStringAsFixed(n >= 10 || unit == 0 ? 0 : 1)} ${units[unit]}';
}

String shortId(dynamic value) {
  final id = '${value ?? ''}';
  return id.length <= 12 ? id : '${id.substring(0, 8)}…';
}

String displayName(Map<String, dynamic> user) {
  final profile = asJsonMap(user['profile']);
  final name = [
    profile['firstName'] ?? profile['first_name'],
    profile['lastName'] ?? profile['last_name'],
  ].where((x) => x != null && '$x'.trim().isNotEmpty).join(' ');
  return name.isNotEmpty
      ? name
      : '${user['name'] ?? user['handle'] ?? user['id'] ?? 'Unknown'}';
}

String owner(Map<String, dynamic> space) {
  final owner = asJsonMap(space['owner']);
  if (owner['deleted'] == true) return appL10n.deletedAccount;
  final handle = owner['handle'] ?? space['owner_handle'];
  return handle == null
      ? shortId(space['owner_id'])
      : '@${'$handle'.replaceFirst(RegExp(r'^@+'), '')}';
}

String machineState(Map<String, dynamic> space) =>
    '${asJsonMap(space['machine'])['state'] ?? space['machine_state'] ?? 'none'}';

String rowId(Map<String, dynamic> row) =>
    '${row['transaction_id'] ?? row['id']}';

double sumOf(List<Map<String, dynamic>> rows, String key) => rows.fold(
  0,
  (sum, row) =>
      sum + asJsonNum(row[key] ?? row['credits'] ?? row['listed_amount']),
);

/// What a model is for: its capability, and the label the console shows.
const modelKinds = <(String, String)>[
  ('chat', 'Agent'),
  ('decision', 'Decision'),
  ('embedding', 'Embedding'),
  ('image', 'Image'),
  ('video', 'Video'),
  ('speech', 'Speech'),
  ('transcription', 'Transcription'),
  ('live', 'Live'),
  ('rerank', 'Rerank'),
];

String modelPurpose(Map<String, dynamic> model) {
  final capabilities = stringList(model['capabilities']);
  for (final (capability, label) in modelKinds.skip(1)) {
    if (capabilities.any((c) => c.contains(capability))) return label;
  }
  return 'Agent';
}

/// A model's prices other than tokens, as the console edits them: the
/// stored unit, the quoted unit and how many stored units one quoted unit is.
const unitFields = <String, List<(String, String, double)>>{
  'image': [('image', '\$ per image', 1)],
  'video': [('second', '\$ per second of video', 1)],
  'speech': [('character', '\$ per 1M characters', 1e6)],
  'transcription': [('second', '\$ per minute of audio', 60)],
  'rerank': [('search', '\$ per search', 1)],
};

/// Kinds also, or only, priced by their tokens.
const tokenPriced = {'chat', 'decision', 'embedding', 'image', 'rerank'};

String _unitUsd(num units) {
  final usd = units / ledgerUnitsPerUsd;
  if (usd <= 0) return '\$0';
  return '\$${usd >= 1 ? usd.toStringAsFixed(2) : compactDecimal(usd, decimals: 8)}';
}

/// What a model costs, in one line: tokens, or its unit, as it is priced.
String modelPriceText(Map<String, dynamic> m) {
  if (m['unpriced'] == true) return appL10n.needsAPrice2;
  final kind = modelKinds
      .firstWhere(
        (k) => k.$2 == modelPurpose(m),
        orElse: () => modelKinds.first,
      )
      .$1;
  final u = asJsonMap(m['units']);
  final parts = <String>[
    if (asJsonNum(u['image']) > 0) appL10n.pricePerImage(_unitUsd(asJsonNum(u['image']))),
    if (kind == 'video' && asJsonMap(u['second_by']).isNotEmpty)
      asJsonMap(u['second_by']).entries
          .map((e) => '${e.key} ${_unitUsd(asJsonNum(e.value))}/s')
          .join(' · ')
    else if (kind == 'video' && asJsonNum(u['second']) > 0)
      '${_unitUsd(asJsonNum(u['second']))} / second',
    if (kind == 'transcription' && asJsonNum(u['second']) > 0)
      '${_unitUsd(asJsonNum(u['second']) * 60)} / minute',
    if (asJsonNum(u['character']) > 0)
      '${_unitUsd(asJsonNum(u['character']) * 1e6)} / 1M characters',
    if (asJsonNum(u['search']) > 0) '${_unitUsd(asJsonNum(u['search']))} / search',
  ];
  final input = asJsonNum(m['input_price']), output = asJsonNum(m['output_price']);
  if (input > 0 || output > 0 || parts.isEmpty) {
    parts.add(
      output > 0
          ? appL10n.modelPriceInOut(modelPrice(input), modelPrice(output))
          : appL10n.modelPricePerMillionTokens(modelPrice(input)),
    );
  }
  return parts.join(' · ');
}

String logLevel(String value) {
  final v = value.toLowerCase();
  if (v.startsWith('err') || v == 'fatal' || v == 'panic') return 'error';
  if (v.startsWith('warn')) return 'warn';
  if (v == 'debug') return 'debug';
  return 'log';
}

int healthRank(String status) => status == 'fail' || status == 'error'
    ? 0
    : status == 'warn'
    ? 1
    : 2;

String uptime(dynamic value) {
  final seconds = integer(value);
  if (seconds <= 0) return '—';
  final days = seconds ~/ 86400;
  final hours = (seconds % 86400) ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  return days > 0
      ? appL10n.dH(days, hours)
      : hours > 0
      ? appL10n.hM(hours, minutes)
      : '${minutes}m';
}
