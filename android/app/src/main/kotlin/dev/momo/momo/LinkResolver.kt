package dev.momo.momo

import android.content.Context
import android.net.Uri
import android.provider.DocumentsContract

/**
 * Finds the files a document points to (relative links and images) inside the folders
 * the user granted. Blocking calls: run them off the main thread.
 */
class LinkResolver(private val context: Context) {
    private val contentResolver get() = context.contentResolver

    private fun isTree(uri: Uri): Boolean = try {
        DocumentsContract.isTreeUri(uri)
    } catch (_: Exception) {
        false
    }

    private fun treeDocId(tree: Uri): String? = try {
        DocumentsContract.getTreeDocumentId(tree)
    } catch (_: Exception) {
        null
    }

    /** Document id of a plain, tree-based or tree-root URI; `null` when it has none. */
    private fun docIdOf(uri: Uri): String? = try {
        DocumentsContract.getDocumentId(uri)
    } catch (_: Exception) {
        if (isTree(uri)) treeDocId(uri) else null
    }

    private fun inTree(id: String, treeId: String): Boolean =
        id == treeId || id.startsWith(if (treeId.endsWith(":")) treeId else "$treeId/")

    /** The granted tree (longest root) that contains [docId]. */
    private fun findTree(docId: String): Pair<Uri, String>? =
        contentResolver.persistedUriPermissions.map { it.uri }.filter { isTree(it) }
            .mapNotNull { t -> treeDocId(t)?.let { id -> t to id } }
            .filter { inTree(docId, it.second) }
            .maxByOrNull { it.second.length }

    private fun parentId(id: String): String {
        val slash = id.lastIndexOf('/')
        if (slash >= 0) return id.substring(0, slash)
        val colon = id.indexOf(':')
        return if (colon >= 0) id.substring(0, colon + 1) else id
    }

    private fun splitId(id: String): Pair<String, List<String>> {
        val colon = id.indexOf(':')
        val prefix = if (colon >= 0) id.substring(0, colon + 1) else ""
        val path = if (colon >= 0) id.substring(colon + 1) else id
        return prefix to path.split('/').filter { it.isNotEmpty() }
    }

    private fun documentExists(uri: Uri): Boolean = try {
        contentResolver.query(uri, arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID), null, null, null)
            ?.use { it.moveToFirst() } ?: false
    } catch (_: Exception) {
        false
    }

    /** Resolves [relativePath] against the folder of [baseUri]; `null` when it is not reachable. */
    fun resolveRelative(baseUri: String?, relativePath: String): String? {
        if (baseUri == null) return null
        return resolvePathBased(baseUri, relativePath) ?: resolveByChain(Uri.parse(baseUri), relativePath)
    }

    private fun isTreeDocumentUri(uri: Uri): Boolean = try {
        DocumentsContract.isDocumentUri(context, uri) && uri.pathSegments.firstOrNull() == "tree"
    } catch (_: Exception) {
        false
    }

    /** Tree root URI that a tree-based document [uri] belongs to. */
    private fun treeOf(uri: Uri): Uri? {
        val authority = uri.authority ?: return null
        val id = treeDocId(uri) ?: return null
        return DocumentsContract.buildTreeDocumentUri(authority, id)
    }

    /**
     * Document ids from the tree root down to [uri] (inclusive), for providers whose ids are
     * opaque; `null` when the provider cannot tell.
     */
    private fun idChain(uri: Uri): List<String>? = try {
        DocumentsContract.findDocumentPath(contentResolver, uri)?.path?.takeIf { it.isNotEmpty() }
    } catch (_: Exception) {
        null
    }

    private fun childByName(tree: Uri, parentId: String, name: String): String? {
        contentResolver.query(
            DocumentsContract.buildChildDocumentsUriUsingTree(tree, parentId),
            arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID, DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null, null, null,
        )?.use { c ->
            while (c.moveToNext()) if (c.getString(1) == name) return c.getString(0)
        }
        return null
    }

    /** Resolves [relativePath] by walking display names along the provider's own id chain. */
    private fun resolveByChain(base: Uri, relativePath: String): String? {
        if (!isTreeDocumentUri(base)) return null
        val tree = treeOf(base) ?: return null
        val chain = idChain(base) ?: return null
        val rel = Uri.decode(relativePath.substringBefore('#').substringBefore('?'))
        if (rel.isEmpty() || rel.startsWith("/")) return null
        // Start from the folder holding the base document (the base itself when it is the tree root).
        val stack = (if (chain.size > 1) chain.dropLast(1) else chain).toMutableList()
        for (part in rel.split('/')) {
            when (part) {
                "", "." -> {}
                ".." -> if (stack.size <= 1) return null else stack.removeAt(stack.size - 1)
                else -> stack.add(childByName(tree, stack.last(), part) ?: return null)
            }
        }
        if (stack.size <= 1) return null
        val target = DocumentsContract.buildDocumentUriUsingTree(tree, stack.last())
        return if (documentExists(target)) target.toString() else null
    }

    private fun resolvePathBased(baseUri: String, relativePath: String): String? {
        val baseId = docIdOf(Uri.parse(baseUri)) ?: return null
        val (tree, treeId) = findTree(baseId) ?: return null
        val folderId = if (baseId == treeId) treeId else parentId(baseId)
        val rel = Uri.decode(relativePath.substringBefore('#').substringBefore('?'))
        if (rel.isEmpty() || rel.startsWith("/")) return null
        val (prefix, base) = splitId(folderId)
        val segments = base.toMutableList()
        for (part in rel.split('/')) {
            when (part) {
                "", "." -> {}
                ".." -> if (segments.isEmpty()) return null else segments.removeAt(segments.size - 1)
                else -> segments.add(part)
            }
        }
        val targetId = prefix + segments.joinToString("/")
        if (!inTree(targetId, treeId) || targetId == treeId) return null
        val target = DocumentsContract.buildDocumentUriUsingTree(tree, targetId)
        return if (documentExists(target)) target.toString() else null
    }

    /** Initial location for the folder picker: the folder that holds [uri], when known. */
    fun parentFolderHint(uri: Uri): String? {
        val authority = uri.authority ?: return null
        if (authority != EXTERNAL_STORAGE) return null
        val id = try {
            DocumentsContract.getDocumentId(uri)
        } catch (_: Exception) {
            return null
        }
        return DocumentsContract.buildDocumentUri(authority, parentId(id)).toString()
    }

    companion object {
        const val EXTERNAL_STORAGE = "com.android.externalstorage.documents"
    }
}
