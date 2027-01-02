//
// TransferRedirectResolver.swift
//

import Foundation
import os

/// Finds out where a book file is served from, before a background `URLSession` fetches it.
///
/// The system follows redirects of background transfers without asking the delegate and keeps
/// every header, so a request with credentials must never be redirected off its origin there.
/// This sends it in the foreground session, which keeps the origin rules, and stops at the
/// response headers or at the first redirect that leaves the origin.
nonisolated final class TransferRedirectResolver: NSObject, URLSessionDataDelegate {
  enum Destination: Sendable {
    /// The origin answers itself, with this status.
    case origin(statusCode: Int)
    /// Another origin has the file; this request carries no credentials.
    case redirected(URLRequest)
  }

  private struct State {
    var destination: Destination?
    /// Set when the task ended, which a cancellation can do before anyone waits for it.
    var result: Result<Destination, Error>?
    var continuation: CheckedContinuation<Destination, Error>?
  }

  private let state = OSAllocatedUnfairLock(initialState: State())

  /// Throws `CancellationError` when the caller is cancelled or `session` was left or moved.
  static func resolve(_ request: URLRequest, session: InstanceSession) async throws -> Destination {
    let resolver = TransferRedirectResolver()
    guard let task = try? session.makeTask(in: session.urlSession, { $0.dataTask(with: request) })
    else { throw CancellationError() }
    task.delegate = resolver
    return try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        let result = resolver.state.withLock { state in
          if state.result == nil { state.continuation = continuation }
          return state.result
        }
        if let result {
          continuation.resume(with: result)
        } else {
          task.resume()
        }
      }
    } onCancel: {
      task.cancel()
    }
  }

  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    let originalURL = task.originalRequest?.url
    guard !HTTPOrigin.allowsScopedHeaders(from: originalURL, to: request.url) else {
      completionHandler(request)
      return
    }
    let stripped = CustomHeaderRedirectDelegate.strippingSensitiveHeaders(
      from: request, originalURL: originalURL)
    state.withLock { $0.destination = .redirected(stripped) }
    completionHandler(nil)
  }

  func urlSession(
    _ session: URLSession,
    dataTask: URLSessionDataTask,
    didReceive response: URLResponse,
    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
  ) {
    if let response = response as? HTTPURLResponse {
      state.withLock { state in
        state.destination = state.destination ?? .origin(statusCode: response.statusCode)
      }
    }
    completionHandler(.cancel)
  }

  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    let (result, continuation) = state.withLock { state in
      let result: Result<Destination, Error>
      if let destination = state.destination {
        result = .success(destination)
      } else if let error, (error as? URLError)?.code != .cancelled {
        result = .failure(error)
      } else {
        result = .failure(CancellationError())
      }
      state.result = result
      defer { state.continuation = nil }
      return (result, state.continuation)
    }
    continuation?.resume(with: result)
  }
}
