import 'dart:async';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';

void main() {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BlocProvider(
        create: (_) => MyPaginationBloc()..init(),
        child: const MyPagination(),
      ),
    ),
  );
}

class MyPagination extends StatelessWidget {
  const MyPagination({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.read<MyPaginationBloc>();

    return Scaffold(
      appBar: AppBar(title: const Text('Pagination Example')),
      body: PagedListView<int, DataModel>.separated(
        pagingController: model.pagingController,
        builderDelegate: PagedChildBuilderDelegate<DataModel>(
          itemBuilder: (context, data, index) {
            return ListTile(title: Text('Product ${data.id}'));
          },
          firstPageProgressIndicatorBuilder: (_) {
            return const Center(child: CircularProgressIndicator());
          },
          newPageProgressIndicatorBuilder: (_) {
            return const Center(child: CircularProgressIndicator());
          },
          firstPageErrorIndicatorBuilder: (_) {
            return const Center(child: Text('Failed to load data'));
          },
          newPageErrorIndicatorBuilder: (_) {
            return const Center(child: Text('Failed to load more data'));
          },
          noItemsFoundIndicatorBuilder: (_) {
            return const Center(child: Text('No Data Found'));
          },
        ),
        separatorBuilder: (_, _) {
          return const SizedBox(height: 12);
        },
      ),
    );
  }
}

class MyPaginationBloc extends Bloc<MyPaginationEvent, MyPaginationState> {
  MyPaginationBloc() : super(const MyPaginationState()) {
    on<UpdateSkipEvent>(_handleUpdateSkipEvent);
    on<UpdateDataEvent>(_handleUpdateDataEvent);
    on<UpdateLoadingEvent>(_handleUpdateLoadingEvent);
  }

  final pagingController = PagingController<int, DataModel>(firstPageKey: 0);

  final Dio dio = Dio();

  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;

    _isInitialized = true;

    pagingController.addPageRequestListener(_handlePageLimitEvent);
  }

  void _handleUpdateSkipEvent(
    UpdateSkipEvent event,
    Emitter<MyPaginationState> emit,
  ) {
    emit(state.copyWith(skip: event.skip));
  }

  void _handleUpdateLoadingEvent(
    UpdateLoadingEvent event,
    Emitter<MyPaginationState> emit,
  ) {
    emit(state.copyWith(isLoading: event.isLoading));
  }

  void _handleUpdateDataEvent(
    UpdateDataEvent event,
    Emitter<MyPaginationState> emit,
  ) {
    final newData = event.data;

    if (newData.length < 10) {
      pagingController.appendLastPage(newData);
    } else {
      final nextPageKey = state.skip + 10;

      pagingController.appendPage(newData, nextPageKey);
    }

    if (!event.completer.isCompleted) {
      event.completer.complete(true);
    }
  }

  Future<void> _handlePageLimitEvent(int skip) async {
    add(UpdateSkipEvent(skip: skip));

    try {
      add(UpdateLoadingEvent(isLoading: true));

      final response = await _fetchDataFromServer(skip);

      if (response != null) {
        final completer = Completer<bool>();

        add(UpdateDataEvent(data: response, completer: completer));

        await completer.future;
      }
    } catch (e) {
      if (kDebugMode) {
        print(e);
      }

      pagingController.error = e;
    } finally {
      add(UpdateLoadingEvent(isLoading: false));
    }
  }

  Future<List<DataModel>?> _fetchDataFromServer(int skip) async {
    try {
      final response = await dio.get(
        'https://dummyjson.com/products',
        queryParameters: {'limit': 10, 'skip': skip},
      );

      if (response.data['products'] != null) {
        return (response.data['products'] as List)
            .map((e) => DataModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      return null;
    } catch (e) {
      if (kDebugMode) {
        print(e);
      }

      return null;
    }
  }

  @override
  Future<void> close() {
    pagingController.dispose();
    return super.close();
  }
}

class MyPaginationState extends Equatable {
  const MyPaginationState({this.skip = 0, this.isLoading = false});

  final int skip;
  final bool isLoading;

  MyPaginationState copyWith({int? skip, bool? isLoading}) {
    return MyPaginationState(
      skip: skip ?? this.skip,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  List<Object?> get props => [skip, isLoading];
}

abstract class MyPaginationEvent {}

class UpdateSkipEvent extends MyPaginationEvent {
  UpdateSkipEvent({required this.skip});

  final int skip;
}

class UpdateDataEvent extends MyPaginationEvent {
  UpdateDataEvent({required this.data, required this.completer});

  final List<DataModel> data;
  final Completer<bool> completer;
}

class UpdateLoadingEvent extends MyPaginationEvent {
  UpdateLoadingEvent({required this.isLoading});

  final bool isLoading;
}

class DataModel {
  DataModel({required this.id});

  factory DataModel.fromJson(Map<String, dynamic> json) {
    return DataModel(id: json['id'].toString());
  }

  final String id;
}
