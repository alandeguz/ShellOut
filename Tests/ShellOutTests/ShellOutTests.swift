/**
 *  ShellOut
 *  Copyright (c) Alan DeGuzman 2026
 *  Copyright (c) John Sundell 2017
 *  Licensed under the MIT license. See LICENSE file.
 */

import Foundation
import Testing
@testable import ShellOut

@Suite(.serialized)
struct ShellOutTests {
    
    @Test func `Run command without arguments`() throws {
        let uptime = try shellOut(to: "uptime")
        #expect(uptime.contains("load average"))
    }

    @Test func `Run command with arguments`() throws {
        let echo = try shellOut(to: "echo", arguments: ["Hello world"])
        #expect(echo == "Hello world")
    }

    @Test func `Run command with inline arguments`() throws {
        let echo = try shellOut(to: "echo \"Hello world\"")
        #expect(echo == "Hello world")
    }

    @Test func `Run command at path`() throws {
        try shellOut(to: "echo \"Hello\" > \(NSTemporaryDirectory())ShellOutTests-SingleCommand.txt")

        let textFileContent = try shellOut(
            to: "cat ShellOutTests-SingleCommand.txt",
            at: NSTemporaryDirectory()
        )

        #expect(textFileContent == "Hello")
    }

    @Test func `Run command at path containing space`() throws {
        try shellOut(to: "mkdir -p \"ShellOut Test Folder\"", at: NSTemporaryDirectory())
        try shellOut(to: "echo \"Hello\" > File", at: NSTemporaryDirectory() + "ShellOut Test Folder")

        let output = try shellOut(to: "cat \(NSTemporaryDirectory())ShellOut\\ Test\\ Folder/File")
        #expect(output == "Hello")
    }

    @Test func `Run command at path containing tilde`() throws {
        let homeContents = try shellOut(to: "ls", at: "~")
        #expect(!homeContents.isEmpty)
    }

    @Test func `Run series of commands`() throws {
        let echo = try shellOut(to: ["echo \"Hello\"", "echo \"world\""])
        #expect(echo == "Hello\nworld")
    }

    @Test func `Run series of commands at path`() throws {
        try shellOut(to: [
            "cd \(NSTemporaryDirectory())",
            "mkdir -p ShellOutTests",
            "echo \"Hello again\" > ShellOutTests/MultipleCommands.txt"
        ])

        let textFileContent = try shellOut(to: [
            "cd ShellOutTests",
            "cat MultipleCommands.txt"
        ], at: NSTemporaryDirectory())

        #expect(textFileContent == "Hello again")
    }

    @Test func `Throw ShellOutError for failed command`() throws {
        let error = try #require(throws: ShellOutError.self) {
            try shellOut(to: "cd", arguments: ["notADirectory"])
        }

        #expect(error.message.contains("notADirectory"))
        #expect(error.output.isEmpty)
        #expect(error.terminationStatus != 0)
    }

    @Test func `Describe error`() throws {
        let errorMessage = "Hey, I'm an error!"
        let output = "Some output"

        let error = ShellOutError(
            terminationStatus: 7,
            errorData: try #require(errorMessage.data(using: .utf8)),
            outputData: try #require(output.data(using: .utf8))
        )

        let expectedErrorDescription = """
                                       ShellOut encountered an error
                                       Status code: 7
                                       Message: "Hey, I'm an error!"
                                       Output: "Some output"
                                       """

        #expect("\(error)" == expectedErrorDescription)
        #expect(error.localizedDescription == expectedErrorDescription)
    }

    @Test func `Capture output with handle`() throws {
        let pipe = Pipe()
        let output = try shellOut(
            to: "echo",
            arguments: ["Hello"],
            outputHandle: pipe.fileHandleForWriting
        )
        let capturedData = pipe.fileHandleForReading.readDataToEndOfFile()

        #expect(output == "Hello")
        #expect(output + "\n" == String(data: capturedData, encoding: .utf8))
    }

    @Test func `Capture error with handle`() throws {
        let pipe = Pipe()
        let error = try #require(throws: ShellOutError.self) {
            try shellOut(
                to: "cd",
                arguments: ["notADirectory"],
                errorHandle: pipe.fileHandleForWriting
            )
        }

        #expect(error.message.contains("notADirectory"))
        #expect(error.output.isEmpty)
        #expect(error.terminationStatus != 0)

        let capturedData = pipe.fileHandleForReading.readDataToEndOfFile()
        #expect(error.message + "\n" == String(data: capturedData, encoding: .utf8))
    }

    @Test func `Run Git commands`() throws {
        let tempFolderPath = NSTemporaryDirectory()
        try shellOut(to: "rm -rf GitTestOrigin", at: tempFolderPath)
        try shellOut(to: "rm -rf GitTestClone", at: tempFolderPath)

        let originPath = tempFolderPath + "/GitTestOrigin"
        try shellOut(to: .createFolder(named: "GitTestOrigin"), at: tempFolderPath)
        try shellOut(to: .gitInit(), at: originPath)
        try shellOut(to: .createFile(named: "Test", contents: "Hello world"), at: originPath)
        try shellOut(to: .gitCommit(message: "Commit"), at: originPath)

        let clonePath = tempFolderPath + "/GitTestClone"
        let cloneURL = URL(fileURLWithPath: originPath)
        try shellOut(to: .gitClone(url: cloneURL, to: "GitTestClone"), at: tempFolderPath)

        let filePath = clonePath + "/Test"
        #expect(try shellOut(to: .readFile(at: filePath)) == "Hello world")

        try shellOut(to: .createFile(named: "Test", contents: "Hello again"), at: originPath)
        try shellOut(to: .gitCommit(message: "Commit"), at: originPath)

        try shellOut(to: .gitPull(), at: clonePath)
        #expect(try shellOut(to: .readFile(at: filePath)) == "Hello again")
    }

    @Test func `Run Swift Package Manager commands`() throws {
        let tempFolderPath = NSTemporaryDirectory()
        try shellOut(to: "rm -rf SwiftPackageManagerTest", at: tempFolderPath)
        try shellOut(to: .createFolder(named: "SwiftPackageManagerTest"), at: tempFolderPath)

        let packagePath = tempFolderPath + "/SwiftPackageManagerTest"
        try shellOut(to: .createSwiftPackage(), at: packagePath)
        #expect(try !shellOut(to: .readFile(at: packagePath + "/Package.swift")).isEmpty)

        try shellOut(to: .buildSwiftPackage(), at: packagePath)
        #expect(try shellOut(to: "ls -a", at: packagePath).contains(".build"))

        try shellOut(to: .generateSwiftPackageXcodeProject(), at: packagePath)
        #expect(try shellOut(to: "ls -a", at: packagePath).contains("SwiftPackageManagerTest.xcodeproj"))
    }
    
}
