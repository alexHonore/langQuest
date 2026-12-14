// Stable across languages and reloads. This is only a display label: server
// operations always use the full installation key, never the generated name.
const colors =
  'Amber Azure Coral Gold Indigo Jade Lavender Lemon Lilac Mint Olive Peach Pearl Ruby Silver Teal'.split(
    ' ',
  );
const places =
  'Alpine Apple Cloud Cedar Dune Forest Garden Harbor Hill Island Lake Maple Meadow Moon Ocean Pine Rain River Sea Sky Snow Star Stone Sun Tidal Valley Water Willow Wind Winter Wood Spring'.split(
    ' ',
  );
const animals =
  'Badger Bear Bee Bird Bunny Crane Deer Dove Duck Eagle Finch Fox Frog Gecko Hawk Heron Koala Lark Lion Lynx Moth Otter Owl Panda Puffin Robin Seal Swan Tiger Turtle Whale Wren'.split(
    ' ',
  );

export function deviceLabel(id: string) {
  // Mix the complete pseudonymous key, including keys with a common prefix.
  let n = 2166136261;
  for (const char of id) n = Math.imul(n ^ char.charCodeAt(0), 16777619);
  return [
    colors[n & 15],
    places[(n >>> 4) & 31],
    animals[(n >>> 9) & 31],
    String((n >>> 14) % 100).padStart(2, '0'),
  ].join(' ');
}

export function deviceLabels(devices: readonly { id: string }[]) {
  const groups = new Map<string, string[]>();
  for (const { id } of devices) {
    const label = deviceLabel(id);
    const group = groups.get(label) ?? [];
    group.push(id);
    groups.set(label, group);
  }
  const names = new Map<string, string>();
  for (const [label, ids] of groups) {
    let length = 0;
    if (ids.length > 1) {
      length = 4;
      while (length < 32 && new Set(ids.map((id) => id.slice(0, length))).size < ids.length)
        length++;
    }
    for (const id of ids) names.set(id, length ? label + ' · ' + id.slice(0, length) : label);
  }
  return names;
}
