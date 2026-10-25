/// Variable scopes exposed by TavernHelper.
enum TavernVariableScope { global, character, chat, preset, message }

extension TavernVariableScopeName on TavernVariableScope {
  String get wireName => name;
}
