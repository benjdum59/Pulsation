import StoreKit
import Combine

@MainActor
final class PurchaseService: ObservableObject {
    static let productID = "com.bdt.pulsation.watchkitapp.pro.lifetime"
    @Published private(set) var isPro = false
    @Published private(set) var product: Product?
    @Published private(set) var message: String?
    @Published private(set) var isLoadingProduct = false
    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.process(result)
            }
        }
        Task { await loadProduct(); await refreshEntitlements() }
    }

    deinit { updatesTask?.cancel() }

    func loadProduct() async {
        guard !isLoadingProduct else { return }
        isLoadingProduct = true
        defer { isLoadingProduct = false }
        do { product = try await Product.products(for: [Self.productID]).first }
        catch { message = error.localizedDescription }
        if product == nil, message == nil { message = L10n.proProductUnavailable }
        if product != nil { message = nil }
    }

    func purchase() async {
        guard let product else { return }
        do {
            if case let .success(result) = try await product.purchase() { await process(result) }
        } catch { message = error.localizedDescription }
    }

    func restore() async {
        do { try await AppStore.sync(); await refreshEntitlements() }
        catch { message = error.localizedDescription }
    }

    func refreshEntitlements() async {
        var entitled = false
        for await result in Transaction.currentEntitlements {
            if case let .verified(transaction) = result, transaction.productID == Self.productID,
               transaction.revocationDate == nil { entitled = true }
        }
        isPro = entitled
    }

    private func process(_ result: VerificationResult<Transaction>) async {
        guard case let .verified(transaction) = result else { return }
        if transaction.productID == Self.productID { await refreshEntitlements() }
        await transaction.finish()
    }
}
