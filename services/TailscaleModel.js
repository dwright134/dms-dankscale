function isMullvadName(name) {
    return /\.mullvad\.ts\.net\.?$/i.test(name || "");
}

function matchesDevice(device, query) {
    return [device.name, device.hostName, device.dnsName, device.os, device.owner]
        .concat(device.ips || [])
        .some(value => (value || "").toLowerCase().includes(query));
}

function canSendToDevice(self, device) {
    if (!device || device.isSelf || !device.online || device.mullvad)
        return false;
    // Unknown (0) and missing values occur on older daemons. Tailscale's
    // TaildropTargetAvailable enum is 1. Other reported values are failures.
    if (typeof device.taildropTarget === "number" && device.taildropTarget !== 0)
        return device.taildropTarget === 1;
    return !!self?.userId && self.userId === device.userId;
}

function accountLabel(profile) {
    if (!profile)
        return "";
    if (profile.nickname && profile.nickname !== profile.account)
        return profile.nickname;
    return profile.tailnet || profile.account || profile.id;
}

function parseAccounts(output) {
    const trimmed = output.trim();
    if (!trimmed)
        return [];
    if (trimmed.startsWith("[")) {
        const profiles = JSON.parse(trimmed);
        return profiles.filter(profile => profile?.id).map(profile => ({
            id: String(profile.id),
            tailnet: profile.tailnet || "",
            account: profile.account || "",
            nickname: profile.nickname || "",
            active: profile.selected === true
        }));
    }
    // Tailscale versions without --json mark the active text row with '*'.
    const profiles = [];
    for (const line of trimmed.split("\n").slice(1)) {
        const match = line.trim().match(/^(\S+)\s+(\S+)\s+(.+?)\s*(\*)?$/);
        if (match)
            profiles.push({ id: match[1], tailnet: match[2], account: match[3], nickname: "", active: !!match[4] });
    }
    return profiles;
}

function parseMullvadExitNodes(output) {
    const lines = output.split(/\r?\n/);
    const headerIndex = lines.findIndex(line => /^\s*IP\s+HOSTNAME\s+COUNTRY\s+CITY\s+STATUS\s*$/.test(line));
    if (headerIndex === -1)
        return [];
    const header = lines[headerIndex];
    const hostStart = header.indexOf("HOSTNAME");
    const countryStart = header.indexOf("COUNTRY");
    const cityStart = header.indexOf("CITY");
    const statusStart = header.indexOf("STATUS");
    const devices = [];
    for (const line of lines.slice(headerIndex + 1)) {
        const dnsName = line.slice(hostStart, countryStart).trim().replace(/\.$/, "");
        if (!isMullvadName(dnsName))
            continue;
        const country = line.slice(countryStart, cityStart).trim();
        const city = line.slice(cityStart, statusStart).trim();
        const location = [city, country].filter(value => value && value !== "-").join(", ");
        const status = line.slice(statusStart).trim();
        const ip = line.slice(0, hostStart).trim();
        devices.push({
            id: dnsName,
            name: location || dnsName.split(".")[0],
            hostName: dnsName.split(".")[0],
            dnsName: dnsName,
            ip: ip,
            ips: ip ? [ip] : [],
            os: "Mullvad",
            mullvad: true,
            online: !/^offline\b/i.test(status),
            exitNodeOption: true,
            routes: []
        });
    }
    return devices;
}
