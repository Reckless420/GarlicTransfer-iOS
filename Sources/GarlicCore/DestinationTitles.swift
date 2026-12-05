import Foundation

public enum DestinationTitles {
    public static func normalized(_ ids:[String])->[String] {
        let valid=ids.map{$0.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()}.filter{SaveOwner.validTitle($0)}
        return Array(Set(valid)).sorted()
    }
    public static func localOnly(console:[String],downloaded:[String])->[String] {
        let known=Set(normalized(console))
        return normalized(downloaded).filter{!known.contains($0)}
    }
    /// Exact catalog names are suggestions, not proof of save compatibility.
    public static func related(_ ids:[String],source:String,index:GameTitleIndex)->[String] {
        guard let name=index.name(for:source) else{return []}
        return normalized(ids).filter { id in
            guard id != source,let other=index.name(for:id) else{return false}
            return name.compare(other,options:[.caseInsensitive,.diacriticInsensitive]) == .orderedSame
        }
    }
    public static func isRelatedDestination(_ id:String,source:String,index:GameTitleIndex)->Bool {
        related([id],source:source,index:index).contains(id)
    }
    public static func matching(_ ids:[String],query:String,index:GameTitleIndex)->[String] {
        let visible=normalized(ids).filter{index.matches(query:query,values:[$0,index.name(for:$0) ?? "Unknown game"])}
        return visible.sorted { lhs,rhs in
            let order=(index.name(for:lhs) ?? "Unknown game").localizedStandardCompare(index.name(for:rhs) ?? "Unknown game")
            return order == .orderedSame ? lhs<rhs : order == .orderedAscending
        }
    }
}
