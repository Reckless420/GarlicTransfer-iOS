import Foundation

public struct SaveGameGroup<Entry>:Identifiable {
    public let id:String
    public let title:String
    public let entries:[Entry]
}
public enum SaveGameGrouping {
    public static func sessionKey(id:UUID,importSession:UUID?,batch:UUID?,originalSelection:String?)->String {
        if let importSession {return "import:"+importSession.uuidString}
        if let batch {return batch.uuidString+":"+(originalSelection ?? "imported")}
        return originalSelection ?? id.uuidString
    }
    public static func titleID(_ raw:String?)->String? {
        guard let raw else{return nil}
        let normalized=raw.uppercased()
        guard normalized.range(of:"^(PPSA|CUSA)[0-9]{5}$",options:.regularExpression) != nil else{return nil}
        return normalized
    }
    /// ReRegion labels are presentation only. Never rename the encrypted
    /// image inside its archive or infer metadata from a filename.
    public static func regionLabel(_ label:String,source:String,target:String)->String {
        guard SaveOwner.validTitle(source),SaveOwner.validTitle(target) else{return label}
        let renamed=label.replacingOccurrences(of:source,with:target,options:.caseInsensitive)
        return renamed.range(of:target,options:.caseInsensitive) != nil ? renamed : target+" - "+renamed
    }
    public static func regionResultFilename(label:String,target:String,operation:Operation)->String? {
        guard SaveOwner.validTitle(target),operation != .decrypt else{return nil}
        let forbidden=CharacterSet(charactersIn:"/\\:\0").union(.controlCharacters)
        let safe=label.components(separatedBy:forbidden).joined(separator:"_")
            .replacingOccurrences(of:target,with:"",options:.caseInsensitive)
            .trimmingCharacters(in:CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn:"-_. ")))
        let stem=safe.lowercased().hasSuffix(".zip") ? String(safe.dropLast(4)) : safe
        // Cap bytes, not characters, for filesystem safety even with Unicode.
        var bounded=""
        for character in stem {
            guard bounded.utf8.count+String(character).utf8.count<=140 else{break}
            bounded.append(character)
        }
        return target+(bounded.isEmpty ? "" : "-"+bounded)+"-"+operation.rawValue+".zip"
    }
    /// Explicit destination titles take precedence; otherwise follow the
    /// source-result chain back to the downloaded original. Never guess
    /// a title from a filename. Cyclic or missing ancestry is unresolved.
    public static func resolve<ID:Hashable>(_ start:ID,target:(ID)->String?,parent:(ID)->ID?,original:(ID)->String?)->String? {
        var current=start,seen=Set<ID>()
        while seen.insert(current).inserted {
            if let title=titleID(target(current)) ?? titleID(original(current)){return title}
            guard let next=parent(current) else{return nil}
            current=next
        }
        return nil
    }
    public static func groups<Entry>(_ entries:[Entry],key:(Entry)->String,title:(String)->String,date:(Entry)->Date?,search:String="",values:(Entry)->[String])->[SaveGameGroup<Entry>] {
        let terms=search.split(whereSeparator:\.isWhitespace)
        let filtered=entries.filter { entry in
            let id=key(entry)
            let text=([title(id),id]+values(entry)).joined(separator:" ")
            return terms.allSatisfy{text.range(of:String($0),options:[.caseInsensitive,.diacriticInsensitive]) != nil}
        }
        let grouped=Dictionary(grouping:filtered,by:key)
        var groups:[SaveGameGroup<Entry>]=[]
        for (id,values) in grouped {
            var dated:[(index:Int,entry:Entry,date:Date)]=[]
            for (index,entry) in values.enumerated() {
                dated.append((index:index,entry:entry,date:date(entry) ?? .distantPast))
            }
            dated.sort { lhs,rhs in
                if lhs.date==rhs.date{return lhs.index>rhs.index}
                return lhs.date>rhs.date
            }
            let sorted:[Entry]=dated.map{$0.entry}
            groups.append(SaveGameGroup(id:id,title:title(id),entries:sorted))
        }
        groups.sort { lhs,rhs in
            let order=lhs.title.localizedStandardCompare(rhs.title)
            return order == .orderedSame ? lhs.id<rhs.id : order == .orderedAscending
        }
        return groups
    }
}
