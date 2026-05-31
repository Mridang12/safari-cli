import Foundation
import SafariCLI

let router = CommandRouter()
let exitCode = router.run(Array(CommandLine.arguments.dropFirst()))
exit(Int32(exitCode))
