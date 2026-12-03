@MainActor
public protocol YouCoordinatorProtocol {
    func redoMap()
    func openLearn()
    func openCourse(_ id: String)
    func openCertificate(_ id: String)
    /// FRI-R15b: a kept table, opened read only over the Friends tab.
    func openTable(_ id: String)
    func signOut()
    func accountDeleted()
}
