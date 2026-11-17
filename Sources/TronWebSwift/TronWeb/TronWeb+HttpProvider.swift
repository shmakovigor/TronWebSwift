//
//  Web3HttpProvider.swift
//  
//
//  Created by mathwallet on 2022/6/29.
//

import Foundation

public class TronWebHttpProvider {
    public var url: URL
    public var session: URLSession = {() -> URLSession in
        let config = URLSessionConfiguration.default
        let urlSession = URLSession(configuration: config)
        return urlSession
    }()
    
    public init?(_ httpProviderURL: URL) {
        guard httpProviderURL.scheme == "http" || httpProviderURL.scheme == "https" else {return nil}
        self.url = httpProviderURL
    }
}

extension TronWebHttpProvider {
    static func GET<K: Decodable>(_ parameters: [String: Any]? = nil, providerURL: URL, session: URLSession)  async throws -> K {
        let url = providerURL.appendingQueryParameters(parameters)
        var urlRequest = URLRequest(url: url, cachePolicy: URLRequest.CachePolicy.reloadIgnoringCacheData)
        urlRequest.httpMethod = "GET"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        let data = try await checkedData(for: urlRequest, session: session)
        return try decode(data)
    }
    
    static func POST<K: Decodable>(_ parameters: [String: Any]? = nil, providerURL: URL, session: URLSession) async throws -> K {
        let data = try await POSTData(parameters, providerURL: providerURL, session: session)
        return try decode(data)
    }

    static func POSTData(_ parameters: [String: Any]? = nil, providerURL: URL, session: URLSession) async throws -> Data {
        var urlRequest = URLRequest(url: providerURL, cachePolicy: URLRequest.CachePolicy.reloadIgnoringCacheData)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        if let p = parameters {
            urlRequest.httpBody = try JSONSerialization.data(withJSONObject: p, options: .fragmentsAllowed)
        }
        return try await checkedData(for: urlRequest, session: session)
    }

    static func checkedData(for urlRequest: URLRequest, session: URLSession) async throws -> Data {
        let (data, response) = try await session.data(for: urlRequest)
        if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
            throw TronWebError.nodeError(desc: "HTTP \(status)")
        }
        if let errResp = try? JSONDecoder().decode(TronWebResponse.Error.self, from: data) {
            throw TronWebError.processingError(desc: errResp.error)
        }
        return data
    }

    static func decode<K: Decodable>(_ data: Data) throws -> K {
        guard let resp = try? JSONDecoder().decode(K.self, from: data) else {
            throw TronWebError.nodeError(desc: "Received an error message from node")
        }
        return resp
    }

    static func isEmptyObject(_ data: Data) -> Bool {
        (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?.isEmpty == true
    }
}

extension TronWebHttpProvider {
    
    public func getChainParameters() async throws -> Protocol_ChainParameters {
        let providerURL = self.url.appending(.getChainParameters)
        return try await TronWebHttpProvider.GET(nil, providerURL: providerURL, session: self.session)
    }
    
    public func getNowBlock() async throws -> Protocol_Block {
        let providerURL = self.url.appending(.getNowBlock)
        return try await TronWebHttpProvider.POST(nil, providerURL: providerURL, session: self.session)
    }
    
    public func getAccount(_ address: TronAddress) async throws -> Protocol_Account {
        let parameters: [String: Encodable] = [
            "address": address.address,
            "visible": true
        ]
        let providerURL = self.url.appending(.getAccount)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func getAccountResource(_ address: TronAddress) async throws -> Protocol_AccountResourceMessage {
        let parameters: [String: Encodable] = [
            "address": address.address,
            "visible": true
        ]
        let providerURL = self.url.appending(.getAccountResource)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func createTransaction(_ contract: Protocol_TransferContract) async throws -> Protocol_Transaction {
        let parameters: [String: Encodable] = [
            "owner_address": contract.ownerAddress.toHexString(),
            "to_address": contract.toAddress.toHexString(),
            "amount": contract.amount,
            "visible": false
        ]
        let providerURL = self.url.appending(.createTransaction)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func transferAsset(_ contract: Protocol_TransferAssetContract) async throws -> Protocol_Transaction {
        let parameters: [String: Encodable] = [
            "owner_address": contract.ownerAddress.toHexString(),
            "to_address": contract.toAddress.toHexString(),
            "asset_name": contract.assetName.toHexString(),
            "amount": contract.amount,
            "visible": false
        ]
        let providerURL = self.url.appending(.transferAsset)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func triggerSmartContract(_ request: TronTriggerSmartContractExtension) async throws -> Protocol_TransactionExtention {
        let parameters: [String: Encodable] = [
            "owner_address": request.contract.ownerAddress.toHexString(),
            "contract_address": request.contract.contractAddress.toHexString(),
            "function_selector": request.functionSelector,
            "parameter": request.parameter.toHexString(),
            "fee_limit": request.feeLimit,
            "call_value": request.contract.callValue,
            "token_id": request.contract.tokenID,
            "call_token_value": request.contract.callTokenValue,
            "visible": false
        ]
        let providerURL = self.url.appending(.triggerSmartContract)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func triggerConstantContract(_ request: TronTriggerSmartContractExtension) async throws -> Protocol_TransactionExtention {
        let parameters: [String: Encodable] = [
            "owner_address": request.contract.ownerAddress.toHexString(),
            "contract_address": request.contract.contractAddress.toHexString(),
            "function_selector": request.functionSelector,
            "parameter": request.parameter.toHexString(),
            "call_value": request.contract.callValue,
            "visible": false
        ]
        let providerURL = self.url.appending(.triggerConstantContract)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func broadcastTransaction(_ transaction: Protocol_Transaction) async throws -> TronTransactionSendingResult {
        let parameters: [String: Encodable] = [
            "transaction": try! transaction.serializedData().toHexString()
        ]
        let providerURL = self.url.appending(.broadcastTransaction)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }
    
    public func getTransactionInfo(_ id: String) async throws -> TronTransactionInfo {
        let parameters: [String: Encodable] = [
            "value": id
        ]
        let providerURL = self.url.appending(.getTransactionInfo)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }

    public func getAccountIfExists(_ address: TronAddress) async throws -> Protocol_Account? {
        let parameters: [String: Encodable] = [
            "address": address.address,
            "visible": true
        ]
        let providerURL = self.url.appending(.getAccount)
        let data = try await TronWebHttpProvider.POSTData(parameters, providerURL: providerURL, session: self.session)
        guard !TronWebHttpProvider.isEmptyObject(data) else {
            return nil
        }
        return try TronWebHttpProvider.decode(data)
    }

    public func getCheckedAccountResource(_ address: TronAddress) async throws -> Protocol_AccountResourceMessage {
        let parameters: [String: Encodable] = [
            "address": address.address,
            "visible": true
        ]
        let providerURL = self.url.appending(.getAccountResource)
        let data = try await TronWebHttpProvider.POSTData(parameters, providerURL: providerURL, session: self.session)
        guard !TronWebHttpProvider.isEmptyObject(data) else {
            return Protocol_AccountResourceMessage()
        }
        let message: Protocol_AccountResourceMessage = try TronWebHttpProvider.decode(data)
        guard message != Protocol_AccountResourceMessage() else {
            throw TronWebError.nodeError(desc: "Unexpected account resource response")
        }
        return message
    }

    public func getBlock(detail: Bool) async throws -> Protocol_Block {
        let parameters: [String: Encodable] = [
            "detail": detail
        ]
        let providerURL = self.url.appending(.getBlock)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }

    public func triggerConstantContract(
        ownerAddress: Data,
        contractAddress: Data,
        data: Data,
        callValue: Int64
    ) async throws -> TronConstantCallResult {
        let parameters: [String: Encodable] = [
            "owner_address": ownerAddress.toHexString(),
            "contract_address": contractAddress.toHexString(),
            "data": data.toHexString(),
            "call_value": callValue,
            "visible": false
        ]
        let providerURL = self.url.appending(.triggerConstantContract)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }

    public func getContract(_ address: TronAddress) async throws -> TronContractInfo {
        let parameters: [String: Encodable] = [
            "value": address.data.toHexString(),
            "visible": false
        ]
        let providerURL = self.url.appending(.getContract)
        return try await TronWebHttpProvider.POST(parameters, providerURL: providerURL, session: self.session)
    }

    public func getTransactionById(_ id: String) async throws -> Protocol_Transaction? {
        let parameters: [String: Encodable] = [
            "value": id
        ]
        let providerURL = self.url.appending(.getTransactionById)
        let data = try await TronWebHttpProvider.POSTData(parameters, providerURL: providerURL, session: self.session)
        guard !TronWebHttpProvider.isEmptyObject(data) else {
            return nil
        }
        return try TronWebHttpProvider.decode(data)
    }
}
