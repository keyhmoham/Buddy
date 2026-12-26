
/// Contract keys for the per-bot entity store. These are set at runtime and
/// mirror the backend bot contract, so new entity types can be added without
/// client changes.
abstract final class BotEntityKeys {
  static const backend = 'backend';
  static const spec = 'spec';
  static const frontend = 'frontend';
  static const resources = 'resources';
  static const cost = 'cost';
  static const widgetDsl = 'widget_dsl';
  static const backendSecret = 'backend_secret';
  static const staticPrefix = 'static/';
  static const assetsPrefix = 'assets/';
}
