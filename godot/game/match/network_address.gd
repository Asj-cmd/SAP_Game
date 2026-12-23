class_name NetworkAddress
extends RefCounted
## Which of this machine's addresses another player can actually reach.
##
## The join code CONTAINS the host's address (LobbyCode), so the address it is
## built from decides whether anybody can use it. Getting it wrong is the most
## common way a first networked session fails, and it fails silently - the
## guest just waits. PLAYTEST.md used to ask the host to look their Tailscale
## address up and type it on a command line; this does the looking.
##
## Preference, best first:
##
##   Tailscale (100.64.0.0/10)  reachable by anyone on the same tailnet, which
##                              is how two homes reach each other today
##   ZeroTier (by adapter name, PT23-1)
##                              reachable by anyone on the same ZeroTier network
##   home network (10/8, 172.16/12, 192.168/16)
##                              reachable from the same house only
##   127.0.0.1                  this computer only - a second window
##
## Presentation-side and advisory. The menu pre-fills the result and the player
## can overwrite it.

## The port a host listens on, and a typed address with no port joins.
const DEFAULT_PORT: int = 24545

const LABEL_TAILSCALE: String = "Tailscale"
const LABEL_ZEROTIER: String = "ZeroTier"
const LABEL_HOME: String = "home network"
const LABEL_THIS_PC: String = "this computer"
const NOTE_ZEROTIER: String = "ZeroTier address - friends on your ZeroTier network can join."

## PT23-1: the pick from this machine's interfaces (best_of_interfaces), so a
## ZeroTier address is known by its adapter.
static func best() -> Dictionary:
	return best_of_interfaces(IP.get_local_interfaces())

## PT23-1: the pick from interfaces as `IP.get_local_interfaces()` gives them
## (dictionaries with `name`, `friendly` and `addresses`), pure so a Mac's, a
## Windows machine's and a Linux machine's lists can be tested. Best first:
## Tailscale (by address), ZeroTier (by adapter: the name or friendly name
## contains "zerotier", or the name starts with "zt" or "feth", any case - a
## prefix, so an unrelated name with "zt" inside is not taken), a home network
## address, then 127.0.0.1. The same IPv4-only rejects as best_of. Returns
## `address` and `note` like best_of, plus `all`: every reachable address found,
## best first, as `{address, label}`; 127.0.0.1 is in it only when nothing else is.
static func best_of_interfaces(interfaces: Array) -> Dictionary:
	var found: Array[Dictionary] = []
	var seen: Dictionary[String, bool] = {}
	for iface: Variant in interfaces:
		if not iface is Dictionary:
			continue
		var zerotier: bool = is_zerotier_interface(String(iface.get("name", "")), String(iface.get("friendly", "")))
		for raw: Variant in iface.get("addresses", []):
			var address: String = String(raw)
			if not _is_ipv4(address) or seen.has(address):
				continue
			var rank: int = -1
			if _is_tailscale(address):
				rank = 0
			elif zerotier and not address.begins_with("127.") and not address.begins_with("169.254."):
				rank = 1
			elif _is_private(address):
				rank = 2
			if rank < 0:
				continue
			seen[address] = true
			found.append({"address": address, "label": _RANKED_LABELS[rank], "rank": rank})
	# Stable: equal ranks keep the order the system listed them in.
	var ordered: Array[Dictionary] = []
	for rank: int in _RANKED_LABELS.size():
		for entry: Dictionary in found:
			if int(entry["rank"]) == rank:
				ordered.append({"address": entry["address"], "label": entry["label"]})
	if ordered.is_empty():
		return {
			"address": "127.0.0.1",
			"note": "No network found - only a second window on this computer can join.",
			"all": [{"address": "127.0.0.1", "label": LABEL_THIS_PC}],
		}
	var best_entry: Dictionary = ordered[0]
	var label: String = String(best_entry["label"])
	var note: String = "Home-network address - only players in the same house can join. " \
		+ "For friends elsewhere, run Tailscale on both computers."
	if label == LABEL_TAILSCALE:
		note = "Tailscale address - friends on your tailnet can join from home."
	elif label == LABEL_ZEROTIER:
		note = NOTE_ZEROTIER
	return {"address": best_entry["address"], "note": note, "all": ordered}

const _RANKED_LABELS: PackedStringArray = [LABEL_TAILSCALE, LABEL_ZEROTIER, LABEL_HOME]

## A ZeroTier adapter: "ZeroTier One [8056c2e21c000001]" (Windows' friendly
## name), "ztabcd1234" (Linux), "feth1234" (Mac).
static func is_zerotier_interface(name: String, friendly: String) -> bool:
	var low_name: String = name.to_lower()
	return low_name.contains("zerotier") or friendly.to_lower().contains("zerotier") \
		or low_name.begins_with("zt") or low_name.begins_with("feth")

## PT23-1: a typed join address, "abc-def.gl.at.ply.gg:41234", "1.2.3.4:41234",
## "localhost" or "1.2.3.4" (no port: DEFAULT_PORT). Text in; `host`, `port` and
## `error` ("" when it is fine) out. Split at the LAST ":". No network.
static func parse_typed(text: String) -> Dictionary:
	var typed: String = text.strip_edges()
	var out: Dictionary = {"host": "", "port": DEFAULT_PORT, "error": ""}
	if typed == "" or typed.contains(" ") or typed.contains("\t"):
		out["error"] = "not an address"
		return out
	var host: String = typed
	var colon: int = typed.rfind(":")
	if colon >= 0:
		host = typed.left(colon)
		var port_text: String = typed.substr(colon + 1)
		if not port_text.is_valid_int() or port_text.contains("-") or port_text.contains("+"):
			out["error"] = "bad port"
			return out
		var port: int = port_text.to_int()
		if port < 1 or port > 65535:
			out["error"] = "bad port"
			return out
		out["port"] = port
	if host == "" or host.contains(":"):
		out["error"] = "no host"
		return out
	out["host"] = host
	return out

## PT23-1: the IPv4 address to connect to for `host`: a numeric IPv4 as it is,
## else a lookup (blocks for up to a few seconds). "" when nothing was found; a
## name with only an IPv6 address counts as not found.
static func resolve(host: String) -> String:
	if _is_ipv4(host):
		return host
	var ip: String = IP.resolve_hostname(host, IP.TYPE_IPV4)
	return ip if _is_ipv4(ip) else ""

## The pick from a given address list (PT16-5: pure, so a Mac's list can be
## tested). IPv4 only: IPv6 (Tailscale's fd7a:115c:a1e0::/48 too), scoped
## link-local (fe80::1%en0, utun tunnels), 169.254.x.x and anything that is not
## four numbers 0-255 are never picked. The order of the list does not matter.
static func best_of(addresses: PackedStringArray) -> Dictionary:
	var lan: String = ""
	for address: String in addresses:
		if not _is_ipv4(address):
			continue
		if _is_tailscale(address):
			return {
				"address": address,
				"note": "Tailscale address - friends on your tailnet can join from home.",
			}
		if lan == "" and _is_private(address):
			lan = address
	if lan != "":
		return {
			"address": lan,
			"note": "Home-network address - only players in the same house can join. "
				+ "For friends elsewhere, run Tailscale on both computers.",
		}
	return {
		"address": "127.0.0.1",
		"note": "No network found - only a second window on this computer can join.",
	}

static func _is_ipv4(address: String) -> bool:
	if address.count(".") != 3 or address.contains(":") or address.contains("%"):
		return false
	for part: String in address.split("."):
		if part == "" or part.length() > 3 or not part.is_valid_int() \
				or part.contains("-") or part.contains("+"):
			return false
		var n: int = part.to_int()
		if n < 0 or n > 255:
			return false
	return true

## Four numbers; only called on what _is_ipv4 passed.
static func _octets(address: String) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for part: String in address.split("."):
		out.append(part.to_int())
	return out

static func _is_tailscale(address: String) -> bool:
	var o: PackedInt32Array = _octets(address)
	return o[0] == 100 and o[1] >= 64 and o[1] <= 127

static func _is_private(address: String) -> bool:
	var o: PackedInt32Array = _octets(address)
	return o[0] == 10 \
		or (o[0] == 172 and o[1] >= 16 and o[1] <= 31) \
		or (o[0] == 192 and o[1] == 168)
