"
Tests that a document parsed from a stream that can't go back, like the streams of an HTTP response, equals the one parsed from the same bytes in memory:

	XMLDOMParser parse: (ZnLimitedReadStream on: bytes readStream limit: bytes size)
"
Class {
	#name : 'XMLForwardOnlyStreamTest',
	#superclass : 'TestCase',
	#category : 'XML-Parser-Tests-Streams',
	#package : 'XML-Parser-Tests',
	#tag : 'Streams'
}

{ #category : 'asserting' }
XMLForwardOnlyStreamTest >> assertParsesAsInMemory: aByteArray [
	| expected |

	expected := self resultOfParsing: aByteArray.
	(self forwardOnlyStreamsOn: aByteArray) do: [:each |
		self
			assert: (self resultOfParsing: each)
			equals: expected]
]

{ #category : 'instance creation' }
XMLForwardOnlyStreamTest >> chunkedStreamOn: aByteArray chunkSize: anInteger [
	| writeStream |

	writeStream := (ByteArray new: aByteArray size) writeStream.
	1 to: aByteArray size by: anInteger do: [:i | | chunk |
		chunk := aByteArray copyFrom: i to: (i + anInteger - 1 min: aByteArray size).
		writeStream
			nextPutAll: (chunk size printStringBase: 16) asByteArray;
			nextPutAll: #[13 10];
			nextPutAll: chunk;
			nextPutAll: #[13 10]].
	writeStream nextPutAll: #[48 13 10 13 10].
	^ ZnChunkedReadStream on: writeStream contents readStream
]

{ #category : 'accessing' }
XMLForwardOnlyStreamTest >> encodedDocuments [
	"with a byte order mark and without, for each encoding of the detector"
	| documents |

	documents := OrderedCollection new.
	(Array
		with: XMLUTF8StreamConverter
		with: XMLUTF16BigEndianStreamConverter
		with: XMLUTF16LittleEndianStreamConverter
		with: XMLUTF32BigEndianStreamConverter
		with: XMLUTF32LittleEndianStreamConverter) do: [:each | | marked |
			marked := each encode: '<a><b>', self text, '</b></a>'.
			documents
				add: marked;
				add: (marked allButFirst: each byteOrderMarkBytes size)].
	^ documents
]

{ #category : 'accessing' }
XMLForwardOnlyStreamTest >> forwardOnlyStreamsOn: aByteArray [
	^ Array
		with: (self limitedStreamOn: aByteArray)
		with: (self chunkedStreamOn: aByteArray chunkSize: 1)
		with: (self chunkedStreamOn: aByteArray chunkSize: 7)
		with: (self chunkedStreamOn: aByteArray chunkSize: 4096)
]

{ #category : 'instance creation' }
XMLForwardOnlyStreamTest >> limitedStreamOn: aByteArray [
	^ ZnLimitedReadStream
		on: aByteArray readStream
		limit: aByteArray size
]

{ #category : 'accessing' }
XMLForwardOnlyStreamTest >> resultOfParsing: aStringOrStream [
	"the document or the error, as a string to compare"
	^ [(XMLDOMParser parse: aStringOrStream) printString]
		on: Error
		do: [:error | error class name, ': ', error messageText]
]

{ #category : 'tests' }
XMLForwardOnlyStreamTest >> testCharacterStream [
	"a character stream understands #position:, but the stream it decodes doesn't"
	| bytes |

	bytes := self text utf8Encoded.
	bytes := '<a>' asByteArray, bytes, '</a>' asByteArray.
	self
		assert:
			(XMLDOMParser parse:
				(ZnCharacterReadStream on: (self limitedStreamOn: bytes)))
					root contentString
		equals: self text
]

{ #category : 'tests' }
XMLForwardOnlyStreamTest >> testDeclaredEncoding [
	| bytes |

	bytes := XMLLatin1StreamConverter encode:
		'<?xml version="1.0" encoding="ISO-8859-1"?><a>', 16rE9 asCharacter asString, '</a>'.
	(self forwardOnlyStreamsOn: bytes) do: [:each |
		self
			assert: (XMLDOMParser parse: each) root contentString
			equals: 16rE9 asCharacter asString]
]

{ #category : 'tests' }
XMLForwardOnlyStreamTest >> testEncodings [
	self encodedDocuments do: [:bytes |
		(self forwardOnlyStreamsOn: bytes) do: [:each |
			self
				assert: (XMLDOMParser parse: each) root contentString
				equals: self text].
		self assertParsesAsInMemory: bytes]
]

{ #category : 'tests' }
XMLForwardOnlyStreamTest >> testShortDocuments [
	"empty, and cut inside of what the detector reads"
	self assertParsesAsInMemory: #[].
	self encodedDocuments do: [:bytes |
		1 to: 5 do: [:i |
			self assertParsesAsInMemory: (bytes first: i)]]
]

{ #category : 'tests' }
XMLForwardOnlyStreamTest >> testStreamConverterAfterPeek [
	"changing the converter goes back before the peeked character"
	| adapter |

	adapter := XMLDecodingReadStreamAdapter nonDecodingOn:
		(self limitedStreamOn: #[16rC3 16rA9]).
	self assert: adapter peek equals: 16rC3 asCharacter.
	adapter streamConverter: XMLUTF8StreamConverter new.
	self assert: adapter upToEnd equals: 16rE9 asCharacter asString
]

{ #category : 'accessing' }
XMLForwardOnlyStreamTest >> text [
	"characters that take one to four bytes in UTF-8"
	^ String withAll: (#(16r68 16rE9 16r20AC 16r1D11E) collect: [:each | each asCharacter])
]
