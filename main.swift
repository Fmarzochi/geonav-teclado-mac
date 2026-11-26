import Cocoa
import ApplicationServices

let supportDir = NSHomeDirectory() + "/Library/Application Support/GeonavTeclado"
let configPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : supportDir + "/config.json"
let logPath = NSHomeDirectory() + "/Library/Logs/GeonavTeclado.log"
if let a = try? FileManager.default.attributesOfItem(atPath: logPath), let n = a[.size] as? Int, n > 1_000_000 {
    try? FileManager.default.removeItem(atPath: logPath)
}

func log(_ s: String) {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    let line = "\(f.string(from: Date())) \(s)\n"
    if let h = FileHandle(forWritingAtPath: logPath) {
        h.seekToEndOfFile()
        h.write(line.data(using: .utf8)!)
        h.closeFile()
    } else {
        FileManager.default.createFile(atPath: logPath, contents: line.data(using: .utf8))
    }
}

struct Config: Decodable {
    let deviceName: String
    let vendorID: Int?
    let productID: Int?
    let keyMapping: [[String]]?
}

func loadConfig() -> Config? {
    guard let data = FileManager.default.contents(atPath: configPath) else { return nil }
    do {
        let c = try JSONDecoder().decode(Config.self, from: data)
        return c.deviceName.isEmpty ? nil : c
    } catch {
        log("invalid config: \(error)")
        return nil
    }
}

var config: Config? = loadConfig()
while config == nil {
    log("config not found or invalid at \(configPath); retrying in 10 s")
    sleep(10)
    config = loadConfig()
}
let cfg = config!

let cancelTitles = ["Cancelar", "Cancel", "Annuler", "Abbrechen", "Annulla", "Annuleren", "Avbryt", "Peruuta", "Anuluj", "Zrušit", "İptal", "Отменить", "Скасувати", "キャンセル", "取消", "취소"]

func attr(_ e: AXUIElement, _ n: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, n as CFString, &v) == .success ? v : nil
}

func children(_ e: AXUIElement) -> [AXUIElement] {
    (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? []
}

func texts(_ e: AXUIElement, _ depth: Int = 0) -> String {
    if depth > 6 { return "" }
    var s = ""
    for k in [kAXTitleAttribute, kAXValueAttribute, kAXDescriptionAttribute] {
        if let t = attr(e, k) as? String { s += t + " " }
    }
    for c in children(e) { s += texts(c, depth + 1) }
    return s
}

func findButton(_ e: AXUIElement, _ titles: [String], _ depth: Int = 0) -> AXUIElement? {
    if depth > 6 { return nil }
    if (attr(e, kAXRoleAttribute) as? String) == "AXButton",
       let t = attr(e, kAXTitleAttribute) as? String, titles.contains(t) {
        return e
    }
    for c in children(e) {
        if let b = findButton(c, titles, depth + 1) { return b }
    }
    return nil
}

func pidsNamed(_ name: String) -> [pid_t] {
    let n = proc_listallpids(nil, 0)
    var pids = [pid_t](repeating: 0, count: Int(n) + 64)
    let got = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
    var out: [pid_t] = []
    var buf = [CChar](repeating: 0, count: 256)
    for i in 0..<Int(max(got, 0)) where pids[i] > 0 {
        if proc_name(pids[i], &buf, 256) > 0, String(cString: buf) == name { out.append(pids[i]) }
    }
    return out
}

func run(_ path: String, _ args: [String]) -> String {
    let t = Process()
    t.executableURL = URL(fileURLWithPath: path)
    t.arguments = args
    let pipe = Pipe()
    t.standardOutput = pipe
    t.standardError = FileHandle.nullDevice
    do { try t.run() } catch { return "" }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    t.waitUntilExit()
    return String(data: data, encoding: .utf8) ?? ""
}

func usage(_ s: String) -> UInt64? {
    let hex = s.lowercased().hasPrefix("0x") ? String(s.dropFirst(2)) : s
    guard let v = UInt64(hex, radix: 16), v <= 0xFFFF else { return nil }
    return 0x7_0000_0000 + v
}

let pairs: [(UInt64, UInt64)] = (cfg.keyMapping ?? []).compactMap { p in
    guard p.count == 2, let s = usage(p[0]), let d = usage(p[1]) else { return nil }
    return (s, d)
}

let remapEnabled = !pairs.isEmpty && cfg.vendorID != nil && cfg.productID != nil
let matchJSON = "{\"VendorID\":\(cfg.vendorID ?? 0),\"ProductID\":\(cfg.productID ?? 0)}"
let mappingJSON = "{\"UserKeyMapping\":[" + pairs.map {
    "{\"HIDKeyboardModifierMappingSrc\":\($0.0),\"HIDKeyboardModifierMappingDst\":\($0.1)}"
}.joined(separator: ",") + "]}"

func keyboardServiceID() -> String? {
    let vid = "0x" + String(cfg.vendorID ?? 0, radix: 16)
    let pid = "0x" + String(cfg.productID ?? 0, radix: 16)
    for line in run("/usr/bin/hidutil", ["list"]).split(separator: "\n") {
        let f = line.split(separator: " ", omittingEmptySubsequences: true)
        if f.count > 7, String(f[0]) == vid, String(f[1]) == pid, line.contains("AppleUserHIDEventService") {
            return String(f[5])
        }
    }
    return nil
}

func activePairs(_ hexID: String) -> Int {
    guard let v = UInt64(hexID.dropFirst(2), radix: 16) else { return -1 }
    let marker = "IORegistryEntryID = \(v);"
    var f = false, k = false, u = false, n = 0
    for raw in run("/usr/bin/hidutil", ["dump", "services", "-f", "text"]).split(separator: "\n", omittingEmptySubsequences: false) {
        let line = String(raw)
        if !f { if line.contains(marker) { f = true }; continue }
        if !k { if line.contains("Class = IOHIDKeyboardFilter;") { k = true }; continue }
        if !u { if line.contains("UserKeyMapping =") { u = true }; continue }
        if line.contains("Src =") { n += 1 }
        if line.trimmingCharacters(in: .whitespaces) == ");" { break }
    }
    return n
}

var lastOK = ""
var lastVerify = Date.distantPast

func maintainKeys() {
    guard let id = keyboardServiceID() else { lastOK = ""; return }
    if id == lastOK && Date().timeIntervalSince(lastVerify) < 30 { return }
    lastVerify = Date()
    var n = activePairs(id)
    if n >= pairs.count {
        if id != lastOK { log("key mapping already active on service \(id)") }
        lastOK = id
        return
    }
    for attempt in 1...6 {
        _ = run("/usr/bin/hidutil", ["property", "--matching", matchJSON, "--set", mappingJSON])
        usleep(700_000)
        n = activePairs(id)
        if n >= pairs.count {
            log("key mapping applied on service \(id) (attempt \(attempt))")
            lastOK = id
            return
        }
    }
    log("WARNING: key mapping not active on service \(id) (active pairs: \(n) of \(pairs.count))")
}

if remapEnabled {
    Thread.detachNewThread {
        while true {
            autoreleasepool { maintainKeys() }
            sleep(3)
        }
    }
}

var trusted = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
log("start; device \"\(cfg.deviceName)\"; key mapping pairs: \(remapEnabled ? pairs.count : 0); accessibility granted = \(trusted)")
Thread.detachNewThread {
    while true {
        sleep(5)
        let t = AXIsProcessTrusted()
        if t != trusted {
            trusted = t
            log("accessibility granted = \(t)")
        }
    }
}

var handled = Set<String>()
while true {
    autoreleasepool {
        for pid in pidsNamed("BluetoothUIServer") {
            let ax = AXUIElementCreateApplication(pid)
            let wins = (attr(ax, kAXWindowsAttribute) as? [AXUIElement]) ?? []
            for w in wins {
                let all = texts(w)
                guard all.contains(cfg.deviceName) else { continue }
                let key = "\(pid)-\(all.hashValue)"
                if let b = findButton(w, cancelTitles) {
                    let r = AXUIElementPerformAction(b, kAXPressAction as CFString)
                    log("pairing request for \"\(cfg.deviceName)\": Cancel pressed (result \(r.rawValue))")
                    handled.insert(key)
                } else if !handled.contains(key) {
                    log("window for \"\(cfg.deviceName)\" without a Cancel button: \(all.prefix(200))")
                    handled.insert(key)
                }
            }
        }
    }
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
}
