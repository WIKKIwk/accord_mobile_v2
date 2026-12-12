part of '../mobile_api.dart';

extension MobileApiAdminItemGroups on MobileApi {
  Future<List<String>> adminItemGroups() async {
    if (await TestModeController.instance.isEnabled()) {
      return TestModeDemoData.itemGroups;
    }
    final response = await _sendAuthorized(
      () => _get(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/admin/item-groups'),
        headers: _headers(requireToken()),
      ),
    );
    if (response.statusCode != 200) {
      throw Exception('Admin item groups failed');
    }
    final json = await decodeJsonListPayload(response.body);
    return json.map((item) => item.toString()).toList();
  }

  Future<List<ItemGroupTreeEntry>> adminItemGroupTree() async {
    if (await TestModeController.instance.isEnabled()) {
      return TestModeDemoData.itemGroupTree;
    }
    return _getJsonList(
      'admin/item-groups/tree',
      decode: ItemGroupTreeEntry.fromJson,
      failure: 'Admin item group tree failed',
    );
  }

  Future<AdminItemGroup> adminCreateItemGroup({
    required String name,
    required String parent,
    required bool isGroup,
  }) async {
    final response = await _sendAuthorized(
      () => _post(
        Uri.parse('${MobileApi.baseUrl}/v1/mobile/admin/item-groups'),
        headers: _headers(requireToken())
          ..['Content-Type'] = 'application/json',
        body: jsonEncode({'name': name, 'parent': parent, 'is_group': isGroup}),
      ),
    );
    if (response.statusCode != 200) {
      throw Exception('Admin item group create failed');
    }
    return AdminItemGroup.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  Future<AdminItemGroup> adminMoveItemGroupParent({
    required String name,
    required String parent,
  }) async {
    return _requestJsonObject(
      _JsonMethod.put,
      'admin/item-groups',
      body: {'name': name, 'parent': parent},
      decode: AdminItemGroup.fromJson,
      onError: (response) => _adminItemMutationException(
        response,
        fallbackCode: 'item_group_parent_move_failed',
        fallbackMessage: 'Item group parenti o‘zgartirilmadi',
      ),
    );
  }
}
