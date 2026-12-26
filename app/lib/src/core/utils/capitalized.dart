/// [s] with its first letter large: "running" as "Running".
String capitalized(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
