/// Runs `operation` off every actor, and runs `onCancel` at once when the task is canceled.
///
/// Use this function in an actor when `operation` waits for a different actor or for a task. Do not call
/// `withTaskCancellationHandler` there. The Swift 6.4 optimizer removes the return to the calling actor at the end of its
/// closure (`OptimizeHopToExecutor`). The code after the call then runs on the wrong actor and has a data race.
/// This function has no actor, so the caller always returns to its own actor.
@concurrent
func withCancellationOffActor<Value: Sendable>(operation: @Sendable () async -> Value,
                                               onCancel: @Sendable () -> Void) async -> Value {
    await withTaskCancellationHandler(operation: operation, onCancel: onCancel)
}
