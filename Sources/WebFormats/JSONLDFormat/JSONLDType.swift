import EmbeddedSwiftUtilities

public enum JSONLDType: RawRepresentable, Equatable, Hashable, Sendable {
  public typealias RawValue = String

  case webSite
  case searchAction
  case entryPoint
  case propertyValueSpecification
  case organization
  case person
  case article
  case blogPosting
  case breadcrumbList
  case listItem
  case imageObject
  case videoObject
  case webPage
  case aboutPage
  case contactPage
  case faqPage
  case profilePage
  case searchResultsPage

  public var rawValue: String {
    switch self {
    case .webSite: return "WebSite"
    case .searchAction: return "SearchAction"
    case .entryPoint: return "EntryPoint"
    case .propertyValueSpecification: return "PropertyValueSpecification"
    case .organization: return "Organization"
    case .person: return "Person"
    case .article: return "Article"
    case .blogPosting: return "BlogPosting"
    case .breadcrumbList: return "BreadcrumbList"
    case .listItem: return "ListItem"
    case .imageObject: return "ImageObject"
    case .videoObject: return "VideoObject"
    case .webPage: return "WebPage"
    case .aboutPage: return "AboutPage"
    case .contactPage: return "ContactPage"
    case .faqPage: return "FAQPage"
    case .profilePage: return "ProfilePage"
    case .searchResultsPage: return "SearchResultsPage"
    }
  }

  public init?(rawValue: String) {
    if stringEquals(rawValue, "WebSite") {
      self = .webSite
    } else if stringEquals(rawValue, "SearchAction") {
      self = .searchAction
    } else if stringEquals(rawValue, "EntryPoint") {
      self = .entryPoint
    } else if stringEquals(rawValue, "PropertyValueSpecification") {
      self = .propertyValueSpecification
    } else if stringEquals(rawValue, "Organization") {
      self = .organization
    } else if stringEquals(rawValue, "Person") {
      self = .person
    } else if stringEquals(rawValue, "Article") {
      self = .article
    } else if stringEquals(rawValue, "BlogPosting") {
      self = .blogPosting
    } else if stringEquals(rawValue, "BreadcrumbList") {
      self = .breadcrumbList
    } else if stringEquals(rawValue, "ListItem") {
      self = .listItem
    } else if stringEquals(rawValue, "ImageObject") {
      self = .imageObject
    } else if stringEquals(rawValue, "VideoObject") {
      self = .videoObject
    } else if stringEquals(rawValue, "WebPage") {
      self = .webPage
    } else if stringEquals(rawValue, "AboutPage") {
      self = .aboutPage
    } else if stringEquals(rawValue, "ContactPage") {
      self = .contactPage
    } else if stringEquals(rawValue, "FAQPage") {
      self = .faqPage
    } else if stringEquals(rawValue, "ProfilePage") {
      self = .profilePage
    } else if stringEquals(rawValue, "SearchResultsPage") {
      self = .searchResultsPage
    } else {
      return nil
    }
  }

  public static func == (lhs: JSONLDType, rhs: JSONLDType) -> Bool {
    stringEquals(lhs.rawValue, rhs.rawValue)
  }

  public func hash(into hasher: inout Hasher) {
    for b in Array(rawValue.utf8) {
      hasher.combine(b)
    }
  }
}
