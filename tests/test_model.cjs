const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const model = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, "../services/TailscaleModel.js"), "utf8"), model);

const self = { userId: "7" };
const peer = { userId: "7", online: true, ips: ["100.64.0.8", "fd7a:115c:a1e0::8"] };
assert.equal(model.canSendToDevice(self, peer), true);
assert.equal(model.canSendToDevice(self, { ...peer, userId: "9" }), false);
assert.equal(model.canSendToDevice(self, { ...peer, taildropTarget: 7 }), false);
assert.equal(model.canSendToDevice(self, { ...peer, taildropTarget: 1, mullvad: true }), false);
assert.equal(model.canSendToDevice(self, { ...peer, taildropTarget: 1, online: false }), false);
assert.equal(model.matchesDevice(peer, "a1e0::8"), true);

const accounts = model.parseAccounts(JSON.stringify([
    { id: "work", tailnet: "company", account: "user@example.com", nickname: "Work VPN", selected: true },
    { id: "home", tailnet: "personal", account: "user@example.com", nickname: "user@example.com" }
]));
assert.equal(accounts[0].active, true);
assert.equal(model.accountLabel(accounts[0]), "Work VPN");
assert.equal(model.accountLabel(accounts[1]), "personal");
const legacy = model.parseAccounts("ID Tailnet Account\nabcd example user@example.com *");
assert.equal(legacy[0].id, "abcd");
assert.equal(legacy[0].account, "user@example.com");
assert.equal(legacy[0].active, true);

function exitNodeRow(ip, hostname, country, city, status) {
    return " " + [ip.padEnd(16), hostname.padEnd(32), country.padEnd(24), city.padEnd(20), status].join(" ");
}
const table = [
    exitNodeRow("IP", "HOSTNAME", "COUNTRY", "CITY", "STATUS"),
    exitNodeRow("100.64.0.9", "laptop.example.ts.net", "-", "-", "-"),
    exitNodeRow("100.64.0.10", "relay.mullvad.ts.net", "United States", "New York", "-")
].join("\n");
const locations = model.parseMullvadExitNodes(table);
assert.equal(locations.length, 1);
assert.equal(locations[0].name, "New York, United States");
assert.equal(locations[0].ip, "100.64.0.10");
assert.equal(model.matchesDevice(locations[0], "new york"), true);

console.log("Device, Taildrop, account, and Mullvad model checks passed.");
